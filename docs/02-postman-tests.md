# Postman-Tests

Teste die Schnittstelle, bevor du den Shelly anschließt. Immer **Authorization: No Auth**, niemals den `service_role`-Key verwenden.

## Variablen

| Variable | Wert |
|---|---|
| `supabase_rest` | `https://DEIN-PROJEKT-REF.supabase.co/rest/v1` |
| `supabase_publishable_key` | dein Publishable Key |
| `device_id` | deine Geräte-ID |
| `device_write_token` | dein 64-stelliger Geräte-Schlüssel (am besten im Postman Vault) |

## Test 1: Tabellen sind gesperrt

**GET** `{{supabase_rest}}/devices?select=device_id,name&limit=1`
Header: `apikey: {{supabase_publishable_key}}`, `Accept: application/json`

Erwartet:

```json
{ "code": "42501", "message": "permission denied for table devices" }
```

Das ist **gewollt**. Führe den vorgeschlagenen `GRANT SELECT … TO anon` **nicht** aus.

## Test 2: Gültigen Messwert schreiben

**POST** `{{supabase_rest}}/rpc/ingest_measurement`

| Header | Wert |
|---|---|
| `apikey` | `{{supabase_publishable_key}}` |
| `Content-Type` | `application/json` |

Body (raw → JSON):

```json
{
  "p_device_id": "{{device_id}}",
  "p_token": "{{device_write_token}}",
  "p_measured_at": "{{$isoTimestamp}}",
  "p_power_w": 42.5,
  "p_energy_wh": 1234.56,
  "p_uptime_s": 3600
}
```

Erwartet: `{"accepted": true, "inserted": true}`

Danach die Testwerte mit `sql/08_test_data_cleanup.sql` entfernen. Besser: ein separates Testgerät mit eigenem Token nutzen, damit keine erfundenen Zählerstände die Verdichtung verfälschen.

## Test 3 (empfohlen): Falscher Token

Gleicher Request mit falschem 64-stelligem Token. Erwartet: Fehler „Gerätekennung oder Schreibschlüssel ungültig“ (SQLSTATE `28000`), kein neuer Messwert. Auch der Token eines anderen Geräts darf nicht funktionieren.

## Test 4 (empfohlen): Duplikat

Zweimal denselben **festen** `p_measured_at` senden (`{{$isoTimestamp}}` ändert sich bei jedem Senden!). Zweite Antwort: `{"accepted": true, "inserted": false}`.

## Häufige Fehler

| Meldung | Ursache |
|---|---|
| `42501 permission denied for table devices` | Falsche URL – `/devices` statt `/rpc/ingest_measurement` |
| `PGRST202 … without parameters` | Falsche Methode – es muss **POST** mit JSON-Body sein |
| `42883 … reject_finalized_measurement() does not exist` | `04_hourly_aggregation.sql` unvollständig ausgeführt – komplett, ohne Teilmarkierung, neu starten |
| Stundentabelle bleibt leer | Cron-Historie prüfen (`05_cron_job.sql`); Spalte `energy_estimated` vorhanden? |
