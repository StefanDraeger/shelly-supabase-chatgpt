-- ============================================================
-- 03_register_device_and_token.sql  –  Gerät registrieren + Token erzeugen
-- ============================================================
-- 1. Ersetze DEINE-GERAETE-ID durch die ID deines Shellys.
--    Abfrage: http://DEINE-SHELLY-IP/rpc/Shelly.GetDeviceInfo  -> Feld "id"
--    (z. B. shellyplugsg3-aabbccddeeff)
-- 2. Ersetze 'Arbeitsplatz' durch einen Anzeigenamen deiner Wahl.
-- ============================================================

-- Schritt 1: Gerät registrieren (mehrfaches Ausführen ist unschädlich)
insert into public.devices (device_id, name)
values ('DEINE-GERAETE-ID', 'Arbeitsplatz')
on conflict (device_id) do nothing;

select device_id, name from public.devices;

-- Schritt 2: Geräte-Schreibschlüssel erzeugen (64 Zeichen)
-- ACHTUNG: Existiert bereits ein Schlüssel, wird er ERSETZT (Rotation).
-- Das Ergebnis (device_write_token) sofort sicher speichern und im
-- Shelly-Script eintragen. Niemals in Chats, Screenshots oder Git posten!
with generated as materialized (
  select
    'DEINE-GERAETE-ID'::text as device_id,
    replace(gen_random_uuid()::text, '-', '')
      || replace(gen_random_uuid()::text, '-', '') as token
), saved as (
  insert into shelly_private.device_credentials (device_id, token_hash)
  select device_id, sha256(convert_to(token, 'UTF8')) from generated
  on conflict (device_id) do update
    set token_hash = excluded.token_hash, enabled = true
  returning device_id
)
select g.device_id, g.token as device_write_token
from generated g join saved s using (device_id);
