-- ============================================================
-- 06_queries.sql  –  Nützliche, rein lesende Abfragen
-- ============================================================
-- Ersetze DEINE-GERAETE-ID. Alle Abfragen verändern keine Daten.
-- ============================================================

-- 1) Aktuelle Leistung und Alter des letzten Messpunkts
select d.name, m.measured_at,
  m.measured_at at time zone 'Europe/Berlin' as measured_local,
  now() - m.measured_at as age,
  m.power_w, m.energy_wh, m.uptime_s
from public.devices d
join lateral (
  select * from public.measurements_buffer b
  where b.device_id = d.device_id
  order by b.measured_at desc limit 1
) m on true
where d.device_id = 'DEINE-GERAETE-ID';

-- 2) Neueste 24 Stundenwerte
select d.name,
  h.hour_start at time zone 'Europe/Berlin' as hour_start_local,
  h.energy_kwh, h.avg_power_w, h.min_power_w, h.max_power_w,
  h.sample_count, h.coverage_seconds, h.status,
  h.energy_estimated, h.quality_reason
from public.hourly_consumption h
join public.devices d using (device_id)
order by h.hour_start desc
limit 24;

-- 3) Exakt die letzte volle Stunde (keine Zeile = evtl. noch nicht verdichtet!)
select d.name, h.*
from public.hourly_consumption h
join public.devices d using (device_id)
where h.device_id = 'DEINE-GERAETE-ID'
  and h.hour_start = (
    date_trunc('hour', now() at time zone 'UTC') at time zone 'UTC'
  ) - interval '1 hour';

-- 4) Archivierte Tageswerte nach deutscher Kalenderzeit
--    (ohne die laufende Stunde)
select
  (hour_start at time zone 'Europe/Berlin')::date as day_local,
  sum(energy_kwh) as known_energy_kwh,
  sum(coverage_seconds) / 3600.0 as covered_hours,
  count(*) filter (where status <> 'complete') as incomplete_buckets,
  bool_or(energy_estimated) as contains_boundary_estimates
from public.hourly_consumption
where device_id = 'DEINE-GERAETE-ID'
group by 1
order by 1 desc;

-- 5) Kosten pro Tag – Beispiel mit 0,35 EUR/kWh (Rechenbeispiel, kein Tarif!)
select
  (hour_start at time zone 'Europe/Berlin')::date as day_local,
  round(sum(energy_kwh)::numeric, 3)        as kwh,
  round((sum(energy_kwh) * 0.35)::numeric, 2) as cost_eur
from public.hourly_consumption
where device_id = 'DEINE-GERAETE-ID'
group by 1
order by 1 desc;

-- 6) Puffergröße und Speicherbedarf
select count(*) as measurements,
       min(measured_at) as first_measurement,
       max(measured_at) as last_measurement
from public.measurements_buffer;

select relname,
       pg_size_pretty(pg_total_relation_size(relid)) as total_size
from pg_catalog.pg_statio_user_tables
where schemaname in ('public', 'shelly_private')
order by pg_total_relation_size(relid) desc;

-- 7) Letzte Messpunkte im Puffer (zur Prüfung nach dem Start)
select id, device_id, measured_at, received_at, power_w, energy_wh, uptime_s
from public.measurements_buffer
where device_id = 'DEINE-GERAETE-ID'
order by measured_at desc
limit 10;
