# Einrichtung Schritt für Schritt

Ausführliche Erklärung mit Bildern: [draeger-it.blog](https://draeger-it.blog)

## 1. Shelly-Geräte-ID herausfinden

Im Browser aufrufen (IP deines Shellys einsetzen):

```text
http://DEINE-SHELLY-IP/rpc/Shelly.GetDeviceInfo
```

Du erhältst u. a. `"id": "shellyplugsg3-aabbccddeeff"`. Diese ID brauchst du in SQL und Script (das Script ermittelt sie selbst).

## 2. Supabase-Projekt vorbereiten

1. Auf [supabase.com](https://supabase.com) ein Projekt anlegen (Region nahe bei dir).
2. Unter **Project Settings → API** die Projekt-URL und den **Publishable Key** notieren.
3. Im **SQL Editor** nacheinander ausführen:
   1. `sql/01_schema.sql`
   2. `sql/02_ingest_measurement.sql`
   3. `sql/03_register_device_and_token.sql` – vorher `DEINE-GERAETE-ID` ersetzen. Das Ergebnis `device_write_token` (64 Zeichen) sofort sicher speichern, es wird nur einmal angezeigt.
   4. `sql/04_hourly_aggregation.sql`
   5. `sql/05_cron_job.sql` (aktiviert `pg_cron`)

> Hinweis: Bei einer bereits laufenden Datenbank erst den Istzustand prüfen. `03` rotiert einen vorhandenen Schlüssel!

## 3. Shelly-Script installieren

1. Shelly-Weboberfläche → **Scripts** → **Create script**.
2. Inhalt von `javascript/shelly_supabase_logger.js` einfügen.
3. Eintragen:
   - `url`: `https://DEIN-PROJEKT-REF.supabase.co/rest/v1/rpc/ingest_measurement`
   - `publishableKey`: dein Publishable Key (Header `apikey`, **nicht** als `Bearer`)
   - `deviceToken`: der 64-stellige Geräte-Schlüssel
4. Speichern, **Start** drücken, **Run on startup** aktivieren.

Erwartete Ausgabe in der Konsole:

```text
Supabase-Logger gestartet fuer shellyplugsg3-...
Messung: 2026-11-23T06:07:08Z | W: 118.4 | Wh: 4572.177
OK: Messpunkt gespeichert.
```

## 4. Prüfen

- `sql/06_queries.sql`, Abfrage 7: neue Zeilen im Puffer.
- Nach der ersten vollen Stunde (+5 Minuten) erscheint eine Zeile in `hourly_consumption`.
- Cron-Historie: Abfrage in `sql/05_cron_job.sql`.

## 5. Datenmodell kurz erklärt

| Tabelle | Aufgabe |
|---|---|
| `devices` | Geräte-ID und Anzeigename |
| `measurements_buffer` | Rohwerte alle ~60 s, werden nach der Verdichtung gelöscht |
| `hourly_consumption` | Dauerhafte Stundenwerte inkl. Datenqualität |
| `shelly_private.device_credentials` | SHA-256-Hash des Geräte-Tokens |

Wichtige Felder:

- `power_w` – momentane Leistung in **W**
- `energy_wh` – Zählerstand in Wh. **Nicht aufsummieren**, nur Differenzen bilden.
- `energy_kwh` – verwertbarer Verbrauch der Stunde in **kWh**
- `status` – `complete`, `partial` (Teilstunde) oder `invalid`
- `energy_estimated` – Stundengrenze wurde zeitanteilig geschätzt (`complete` kann trotzdem `true` sein)

## 6. Rechnen mit Energie und Kosten

- Verbrauch: `(Zähler_Ende_Wh − Zähler_Anfang_Wh) / 1000` kWh
- Kosten: `kWh × Arbeitspreis (€/kWh)`
- Durchschnittsleistung: `energy_kwh × 3.600.000 / coverage_seconds` W
- Hochrechnung nur bei angenommener gleichbleibender Nutzung, z. B. 89 W × 8 h ≈ 0,71 kWh ≈ 0,25 € bei 0,35 €/kWh.
