-- ============================================================
-- 01_schema.sql  –  Grundschema für eine LEERE Supabase-Datenbank
-- ============================================================
-- Erstellt Tabellen, Constraints, Indizes und sperrt alle direkten
-- Tabellenzugriffe (RLS + REVOKE). Geschrieben wird später nur über
-- die RPC-Funktion aus 02_ingest_measurement.sql.
--
-- ACHTUNG: Nicht auf einer bereits laufenden Datenbank ausführen!
-- Ausführen im Supabase SQL Editor.
-- ============================================================

begin;

create schema if not exists shelly_private;
revoke all on schema shelly_private from public, anon, authenticated;

-- Geräte: ID des Shellys + frei wählbarer Anzeigename
create table public.devices (
  device_id  text not null,
  name       text not null,
  created_at timestamptz default now() not null,
  constraint devices_id_not_empty   check (length(trim(both from device_id)) > 0),
  constraint devices_name_not_empty check (length(trim(both from name)) > 0),
  constraint devices_pkey primary key (device_id)
);

-- Minutenpuffer: kurzlebige Rohmesswerte (ca. alle 60 Sekunden)
create table public.measurements_buffer (
  id          bigint generated always as identity not null,
  device_id   text not null,
  measured_at timestamptz not null,                 -- Zeit auf dem Shelly
  received_at timestamptz default now() not null,   -- Zeit auf dem Server
  power_w     double precision not null,            -- momentane Leistung in W
  energy_wh   double precision not null,            -- kumulierter Zähler in Wh (NICHT aufsummieren!)
  uptime_s    bigint,                               -- Laufzeit, hilft beim Erkennen von Neustarts
  constraint measurements_buffer_device_id_fkey foreign key (device_id) references public.devices(device_id),
  constraint measurements_buffer_pkey primary key (id),
  constraint measurements_energy_valid check (energy_wh >= 0 and energy_wh < 'Infinity'::double precision),
  constraint measurements_power_valid  check (power_w   >= 0 and power_w   < 'Infinity'::double precision),
  constraint measurements_unique unique (device_id, measured_at),
  constraint measurements_uptime_valid check (uptime_s is null or uptime_s >= 0)
);

-- Stundenarchiv: dauerhafte, verdichtete Werte
create table public.hourly_consumption (
  device_id           text not null,
  hour_start          timestamptz not null,
  energy_kwh          double precision,
  avg_power_w         double precision,
  min_power_w         double precision,
  max_power_w         double precision,
  sample_count        integer default 0 not null,
  coverage_start      timestamptz,
  coverage_end        timestamptz,
  coverage_seconds    integer default 0 not null,
  status              text not null,                -- complete | partial | invalid
  quality_reason      text,
  power_data_complete boolean default false not null,
  calculated_at       timestamptz default now() not null,
  energy_estimated    boolean default false not null,
  constraint hourly_consumption_device_id_fkey foreign key (device_id) references public.devices(device_id),
  constraint hourly_consumption_pkey primary key (device_id, hour_start),
  constraint hourly_coverage_seconds_valid check (coverage_seconds >= 0 and coverage_seconds <= 3600),
  constraint hourly_coverage_valid check (
    (coverage_start is null and coverage_end is null and coverage_seconds = 0)
    or (
      coverage_start is not null and coverage_end is not null
      and coverage_start >= hour_start
      and coverage_end <= (hour_start + interval '01:00:00')
      and coverage_end >= coverage_start
      and coverage_seconds::numeric <= extract(epoch from (coverage_end - coverage_start))
    )
  ),
  constraint hourly_energy_valid check (energy_kwh is null or (energy_kwh >= 0 and energy_kwh < 'Infinity'::double precision)),
  constraint hourly_sample_count_valid check (sample_count >= 0),
  constraint hourly_start_aligned check (
    hour_start = (date_trunc('hour', (hour_start at time zone 'UTC')) at time zone 'UTC')
  ),
  constraint hourly_status_valid check (status = any (array['complete','partial','invalid']))
);

-- Geräte-Schreibschlüssel: nur als SHA-256-Hash gespeichert
create table shelly_private.device_credentials (
  device_id  text not null,
  token_hash bytea not null,
  enabled    boolean default true not null,
  created_at timestamptz default now() not null,
  constraint device_credentials_device_id_fkey foreign key (device_id) references public.devices(device_id),
  constraint device_credentials_pkey primary key (device_id)
);

create index hourly_consumption_time_idx  on public.hourly_consumption using btree (hour_start);
create index measurements_buffer_time_idx on public.measurements_buffer using btree (measured_at);

-- Row Level Security aktivieren und alle direkten Rechte entziehen
alter table public.devices enable row level security;
revoke all privileges on table public.devices from public, anon, authenticated;

alter table public.measurements_buffer enable row level security;
revoke all privileges on table public.measurements_buffer from public, anon, authenticated;

alter table public.hourly_consumption enable row level security;
revoke all privileges on table public.hourly_consumption from public, anon, authenticated;

alter table shelly_private.device_credentials enable row level security;
revoke all privileges on table shelly_private.device_credentials from public, anon, authenticated;

revoke all privileges on sequence public.measurements_buffer_id_seq from public, anon, authenticated;

commit;
