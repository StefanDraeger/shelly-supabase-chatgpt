-- ============================================================
-- 04_hourly_aggregation.sql  –  Stundenverdichtung + Schutz-Trigger
-- ============================================================
-- Regeln:
--  1. Cutoff = volle UTC-Stunde von (now() - 5 Minuten).
--  2. Je Gerät werden noch nicht archivierte Stunden verarbeitet.
--  3. Zählerintervalle sind nutzbar bei 0 < Abstand <= 120 s,
--     nicht fallendem Energiezähler und nicht fallender Uptime.
--  4. Intervalle über einer Stundengrenze werden zeitanteilig geteilt.
--  5. Größere Lücken werden konservativ ausgeschlossen.
--  6. Finalisierte Stunden werden nicht überschrieben.
--  7. Speichern und Löschen laufen in einer Transaktion.
--  8. Advisory-Lock verhindert parallele Läufe.
--  9. Der letzte Punkt VOR dem Cutoff bleibt als Anker erhalten.
-- 10. Der Trigger weist Messpunkte in finalisierten Stunden ab (22023).
-- ============================================================

begin;

alter table public.hourly_consumption
  add column if not exists energy_estimated boolean not null default false;

-- Trigger-Funktion: verspätete Punkte in abgeschlossenen Stunden abweisen
create or replace function shelly_private.reject_finalized_measurement()
returns trigger
language plpgsql
security definer
set search_path to ''
set "TimeZone" to 'UTC'
as $function$
begin
  if exists (
    select 1
    from public.hourly_consumption h
    where h.device_id = new.device_id
      and h.hour_start = date_trunc('hour', new.measured_at)
  ) then
    raise exception 'Messstunde bereits abgeschlossen'
      using errcode = '22023';
  end if;

  return new;
end;
$function$;
revoke all on function shelly_private.reject_finalized_measurement() from public, anon, authenticated;

drop trigger if exists measurements_check_finalized on public.measurements_buffer;
create trigger measurements_check_finalized
  before insert on public.measurements_buffer
  for each row execute function shelly_private.reject_finalized_measurement();

-- Verdichtungsfunktion (wird stündlich per pg_cron aufgerufen)
create or replace function shelly_private.aggregate_hourly()
returns jsonb
language plpgsql
set search_path to ''
set "TimeZone" to 'UTC'
as $function$
declare
  cutoff        timestamptz := date_trunc('hour', now() - interval '5 minutes');
  dev           record;
  first_raw     timestamptz;
  last_hour     timestamptz;
  hour_begin    timestamptz;
  anchor_id     bigint;
  hours_written integer := 0;
  rows_deleted  integer := 0;
  removed       integer;
begin
  -- Keine parallelen Läufe; Einfügen während der Verdichtung kurz sperren.
  if not pg_try_advisory_xact_lock(814420, 1) then
    return jsonb_build_object('skipped', true);
  end if;
  lock table public.measurements_buffer in share row exclusive mode;

  for dev in select device_id from public.devices loop
    select min(measured_at) into first_raw
    from public.measurements_buffer where device_id = dev.device_id;
    select max(hour_start) into last_hour
    from public.hourly_consumption where device_id = dev.device_id;

    if last_hour is not null then
      hour_begin := last_hour + interval '1 hour';
    elsif first_raw is not null then
      hour_begin := date_trunc('hour', first_raw);
    else
      continue;
    end if;

    while hour_begin < cutoff loop
      with ordered as (
        select measured_at as t0, energy_wh as e0, uptime_s as u0,
          lead(measured_at) over w as t1,
          lead(energy_wh)   over w as e1,
          lead(uptime_s)    over w as u1
        from public.measurements_buffer
        where device_id = dev.device_id
        window w as (order by measured_at)
      ), intervals as (
        select *, extract(epoch from (t1 - t0)) as dt,
          greatest(t0, hour_begin) as seg_start,
          least(t1, hour_begin + interval '1 hour') as seg_end
        from ordered
        where t0 < hour_begin + interval '1 hour' and t1 > hour_begin
      ), usable as (
        select *, extract(epoch from (seg_end - seg_start)) as seconds
        from intervals
        where dt > 0 and dt <= 120 and e1 >= e0
          and (u0 is null or u1 is null or u1 >= u0)
      ), energy_stats as (
        select sum((e1 - e0) * (seconds / dt)::double precision) / 1000.0 as kwh,
          coalesce(sum(seconds), 0) as covered,
          min(seg_start) as covered_start, max(seg_end) as covered_end,
          coalesce(bool_or(seg_start > t0 or seg_end < t1), false) as estimated,
          coalesce(max(dt), 0) as max_gap
        from usable
      ), power_stats as (
        select count(*)::integer as n,
          min(power_w) as pmin, max(power_w) as pmax
        from public.measurements_buffer
        where device_id = dev.device_id
          and measured_at >= hour_begin
          and measured_at <  hour_begin + interval '1 hour'
      )
      insert into public.hourly_consumption (
        device_id, hour_start, energy_kwh,
        avg_power_w, min_power_w, max_power_w, sample_count,
        coverage_start, coverage_end, coverage_seconds,
        status, quality_reason, power_data_complete, energy_estimated
      )
      select dev.device_id, hour_begin, e.kwh,
        -- Mittlere Leistung aus Energie / abgedeckter Zeit
        case when e.covered > 0 then e.kwh * 3600000.0 / e.covered end,
        p.pmin, p.pmax, p.n,
        e.covered_start, e.covered_end, floor(e.covered)::integer,
        case when e.covered = 3600 then 'complete'
             when e.covered > 0    then 'partial' else 'invalid' end,
        nullif(concat_ws('; ',
          case when e.covered = 0 then 'Keine auswertbaren Zaehlerintervalle'
               when e.covered < 3600 then 'Unvollstaendige Zeitabdeckung: Messbeginn, Luecke oder Zaehlerreset' end,
          case when e.estimated then 'Stundengrenze innerhalb eines kurzen Intervalls zeitanteilig aufgeteilt' end
        ), ''),
        e.covered = 3600 and e.max_gap <= 90 and p.n >= 59,
        e.estimated
      from energy_stats e cross join power_stats p;

      hours_written := hours_written + 1;
      hour_begin := hour_begin + interval '1 hour';
    end loop;

    -- Letzten Punkt vor cutoff als Übergang zur nächsten Stunde behalten
    select id into anchor_id
    from public.measurements_buffer
    where device_id = dev.device_id and measured_at < cutoff
    order by measured_at desc limit 1;

    delete from public.measurements_buffer m
    where m.device_id = dev.device_id and m.measured_at < cutoff
      and m.id is distinct from anchor_id;
    get diagnostics removed = row_count;
    rows_deleted := rows_deleted + removed;
  end loop;

  return jsonb_build_object(
    'hours_written', hours_written,
    'buffer_rows_deleted', rows_deleted,
    'processed_before_utc', cutoff
  );
end;
$function$;
revoke all on function shelly_private.aggregate_hourly() from public, anon, authenticated;

commit;
