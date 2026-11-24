-- ============================================================
-- 07_security_checks.sql  –  Kontrollabfragen (nur lesend)
-- ============================================================

-- Ist RLS auf allen vier Tabellen aktiv? (rowsecurity muss true sein)
select schemaname, tablename, rowsecurity
from pg_tables
where (schemaname = 'public' and tablename in
  ('devices', 'measurements_buffer', 'hourly_consumption'))
   or (schemaname = 'shelly_private' and tablename = 'device_credentials')
order by schemaname, tablename;

-- Welche Funktionen sind SECURITY DEFINER und wer darf sie ausführen?
select n.nspname as schema_name, p.proname,
       p.prosecdef as security_definer, p.proacl
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where (n.nspname = 'public' and p.proname = 'ingest_measurement')
   or (n.nspname = 'shelly_private'
       and p.proname in ('aggregate_hourly', 'reject_finalized_measurement'));

-- Direkte Tabellenrechte für anon/authenticated (erwartet: keine Zeilen)
select grantee, table_schema, table_name, privilege_type
from information_schema.role_table_grants
where grantee in ('anon', 'authenticated', 'PUBLIC')
  and table_schema in ('public', 'shelly_private')
  and table_name in ('devices', 'measurements_buffer', 'hourly_consumption', 'device_credentials');
