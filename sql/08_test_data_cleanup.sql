-- ============================================================
-- 08_test_data_cleanup.sql  –  Synthetische Postman-Testwerte entfernen
-- ============================================================
-- Löscht NUR die Testwerte aus dem Postman-Test (42,5 W / 1234,56 Wh /
-- Uptime 3600). Keine pauschale Löschung echter Daten!
-- ============================================================

delete from public.measurements_buffer
where device_id = 'DEINE-GERAETE-ID'
  and power_w = 42.5
  and energy_wh = 1234.56
  and uptime_s = 3600
returning id, measured_at;
