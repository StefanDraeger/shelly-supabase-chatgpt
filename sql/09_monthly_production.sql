-- Optionale Erweiterung für historische Solarerträge aus der Shelly Cloud.
-- Voraussetzung: public.devices aus 01_schema.sql.
-- Einmal vor dem ersten Import im Supabase SQL Editor ausführen.

begin;

create table public.monthly_production (
  device_id text not null references public.devices(device_id),
  month_start date not null check (extract(day from month_start) = 1),
  energy_kwh numeric not null check (energy_kwh >= 0 and energy_kwh < 'Infinity'::numeric),
  source_block text not null check (source_block in ('Verbrauch', 'Gesamt zurückgespeist')),
  period_closed boolean not null,
  imported_at timestamptz not null default now(),
  primary key (device_id, month_start)
);

alter table public.monthly_production enable row level security;

revoke all on public.monthly_production from public, anon, authenticated;

commit;
