-- ============================================================
-- 02_ingest_measurement.sql  –  Schreib-RPC für den Shelly
-- ============================================================
-- Der Shelly ruft diese Funktion per HTTPS-POST auf:
--   POST https://<PROJEKT-REF>.supabase.co/rest/v1/rpc/ingest_measurement
-- Die Funktion prüft Geräte-ID + Token (Hash-Vergleich) und schreibt
-- genau einen Messpunkt in den Puffer. Doppelte Zeitstempel werden
-- ignoriert (inserted: false).
-- ============================================================

create or replace function public.ingest_measurement(
  p_device_id   text,
  p_token       text,
  p_measured_at timestamptz,
  p_power_w     double precision,
  p_energy_wh   double precision,
  p_uptime_s    bigint default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  inserted_count integer;
begin
  -- Gerätekennung und Schreibschlüssel prüfen
  if p_token is null or length(p_token) <> 64 then
    raise exception 'Gerätekennung oder Schreibschlüssel ungültig'
      using errcode = '28000';
  end if;

  if not exists (
    select 1
    from shelly_private.device_credentials c
    where c.device_id = p_device_id
      and c.enabled
      and c.token_hash = pg_catalog.sha256(pg_catalog.convert_to(p_token, 'UTF8'))
  ) then
    raise exception 'Gerätekennung oder Schreibschlüssel ungültig'
      using errcode = '28000';
  end if;

  -- Keine ungültigen oder weit zukünftigen Zeitstempel
  if p_measured_at is null
     or not pg_catalog.isfinite(p_measured_at)
     or p_measured_at > now() + interval '5 minutes'
  then
    raise exception 'Ungültiger Messzeitpunkt'
      using errcode = '22023';
  end if;

  -- Die Wertprüfung übernehmen die Constraints der Puffertabelle.
  insert into public.measurements_buffer (device_id, measured_at, power_w, energy_wh, uptime_s)
  values (p_device_id, p_measured_at, p_power_w, p_energy_wh, p_uptime_s)
  on conflict (device_id, measured_at) do nothing;

  get diagnostics inserted_count = row_count;

  return pg_catalog.jsonb_build_object(
    'accepted', true,
    'inserted', inserted_count = 1
  );
end;
$function$;

-- Nur anon darf die Funktion aufrufen (Shelly nutzt den Publishable Key)
revoke all on function public.ingest_measurement(text, text, timestamptz, double precision, double precision, bigint)
  from public, anon, authenticated;
grant execute on function public.ingest_measurement(text, text, timestamptz, double precision, double precision, bigint)
  to anon;
