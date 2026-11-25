![Shelly-Datenpipeline mit Supabase und ChatGPT](images/Shelly-Datenpipeline%20mit%20Supabase%20und%20ChatGPT.webp)

# Ich frag meine Steckdose! – Shelly + Supabase + ChatGPT

Ein Shelly Plug S Gen3 misst den Stromverbrauch deines Arbeitsplatzes, Supabase speichert die Daten, und ChatGPT beantwortet per Text oder Sprache Fragen wie *„Was hat mein Arbeitsplatz heute verbraucht?“*

📖 **Die ausführliche Schritt-für-Schritt-Anleitung findest du auf meinem Blog: [draeger-it.blog](https://draeger-it.blog)**

## So funktioniert's

![Neon-Energiefluss von Shelly zu ChatGPT: Shelly-Script, HTTPS-POST, Supabase-RPC, Minutenpuffer, stündliche Verdichtung, Stundenarchiv, Supabase-MCP, ChatGPT](images/Neon-Energiefluss%20von%20Shelly%20zu%20ChatGPT.webp)

- Der Shelly sendet **selbst** alle 60 Sekunden – kein Raspberry Pi, kein Python-Sammler, kein Node-RED.
- Minutenwerte liegen nur kurz im Puffer, Stundenwerte bleiben dauerhaft erhalten (spart Speicher im Supabase-Free-Tarif).
- Schreiben darf der Shelly ausschließlich über eine tokengeprüfte Funktion; alle Tabellen sind per RLS gesperrt.

## Was du brauchst

- Shelly Plug S Gen3 (oder ein anderer Gen2+/Gen3-Shelly mit Leistungsmessung, evtl. Script anpassen)
- Ein kostenloses [Supabase](https://supabase.com)-Konto
- Optional: [Postman](https://www.postman.com) zum Testen, ChatGPT mit Supabase-Connector

## Repository-Struktur

| Ordner | Inhalt |
|---|---|
| [`sql/`](sql) | Datenbankschema, Schreib-Funktion, Stundenverdichtung, Cron-Job, Abfragen, Sicherheitschecks |
| [`javascript/`](javascript) | Shelly-Script `shelly_supabase_logger.js` |
| [`docs/`](docs) | Anleitung, Postman-Tests, ChatGPT-Anbindung, Grenzen und Sicherheit |

### SQL-Skripte (in dieser Reihenfolge ausführen)

| Datei | Zweck |
|---|---|
| [`01_schema.sql`](sql/01_schema.sql) | Tabellen, Constraints, Indizes, RLS |
| [`02_ingest_measurement.sql`](sql/02_ingest_measurement.sql) | RPC-Funktion, in die der Shelly schreibt |
| [`03_register_device_and_token.sql`](sql/03_register_device_and_token.sql) | Gerät eintragen, Schreibschlüssel erzeugen |
| [`04_hourly_aggregation.sql`](sql/04_hourly_aggregation.sql) | Stundenverdichtung und Schutz-Trigger |
| [`05_cron_job.sql`](sql/05_cron_job.sql) | Stündlicher pg_cron-Job |
| [`06_queries.sql`](sql/06_queries.sql) | Nützliche Leseabfragen |
| [`07_security_checks.sql`](sql/07_security_checks.sql) | Kontrolle von RLS und Rechten |
| [`08_test_data_cleanup.sql`](sql/08_test_data_cleanup.sql) | Postman-Testwerte wieder löschen |

## Schnellstart

1. Neues Supabase-Projekt anlegen.
2. SQL-Skripte `01` bis `05` im SQL Editor ausführen (vorher in `03` die Geräte-ID eintragen und den erzeugten Token sicher notieren).
3. [`javascript/shelly_supabase_logger.js`](javascript/shelly_supabase_logger.js) in die Shelly-Weboberfläche kopieren, Projekt-URL, Publishable Key und Token eintragen, starten.
4. Mit [`06_queries.sql`](sql/06_queries.sql) prüfen, ob Daten ankommen.

Details: [`docs/01-einrichtung.md`](docs/01-einrichtung.md)

## Optionale Erweiterung: Historische Solarerträge importieren

Wenn du Monatswerte eines Balkonkraftwerks aus der Shelly Cloud importieren möchtest, brauchst du das Basisschema aus [`01_schema.sql`](sql/01_schema.sql). Bei einem bestehenden Projekt mit `public.devices` kannst du direkt mit der Erweiterung beginnen.

1. Führe [`09_monthly_production.sql`](sql/09_monthly_production.sql) einmal im Supabase SQL Editor aus. Das Skript legt die Monatstabelle an und aktiviert RLS.
2. Registriere das Balkonkraftwerk in `public.devices`. Verwende dieselbe Geräte-ID im Python-Skript für den CSV-Import. Für diesen Import brauchst du keinen Geräte-Token.
3. Erzeuge aus deinen CSV-Exporten die Datei `import_production.sql` mit dem Python-Skript und führe sie im Supabase SQL Editor aus.

Die Anleitung zum CSV-Export und zur Umwandlung findest du im [Beitrag zu historischen Shelly-Daten](https://draeger-it.blog/balkonkraftwerk-shelly-csv-supabase-chatgpt/).

## Sicherheit

- **Niemals** Publishable Key oder Geräte-Token ins Repository committen. Die Platzhalter `DEIN-…` / `HIER_…` lokal ersetzen.
- Keinen `service_role`- oder Secret-Key auf den Shelly legen.
- Mehr dazu in [`docs/04-grenzen-und-sicherheit.md`](docs/04-grenzen-und-sicherheit.md).

## Hinweis

Das Projekt ist ein Bastel- und Lernprojekt. Gemessen wird die Steckdose, nicht automatisch das ganze Zimmer. Der Strompreis in den Beispielen (0,35 €/kWh) ist nur ein Rechenbeispiel.

---

Autor: Stefan Draeger · [draeger-it.blog](https://draeger-it.blog)
