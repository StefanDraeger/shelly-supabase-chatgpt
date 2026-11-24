# Grenzen und Sicherheit

## Sicherheitskonzept

- Zwei Schlüssel: **Publishable Key** (Header `apikey`) und **Geräte-Schreibschlüssel** (64 Zeichen, JSON-Feld `p_token`).
- Der Geräte-Schlüssel wird nur als SHA-256-Hash gespeichert und gilt für genau eine `p_device_id`.
- RLS ist auf allen Tabellen aktiv, `PUBLIC`, `anon` und `authenticated` haben keine Tabellenrechte.
- `ingest_measurement` ist `SECURITY DEFINER` mit leerem `search_path` und der einzige Schreibweg des Shellys.
- Die Verdichtung ist nur für `postgres` ausführbar (Cron).
- Keine Admin-, Secret- oder `service_role`-Schlüssel auf dem Shelly.
- Wurde ein Schlüssel versehentlich veröffentlicht: Token mit `03_register_device_and_token.sql` neu erzeugen und im Shelly ersetzen.

Regelmäßig prüfen: `sql/07_security_checks.sql`. Zusätzlich die Supabase-Security-Advisors lesen (z. B. öffentliche `SECURITY DEFINER`-Funktionen wie `rls_auto_enable()` untersuchen, nicht blind ändern).

## Technische Grenzen

- Die 60-Sekunden-Abtastung garantiert keine echten Min-/Max-Werte zwischen den Messpunkten.
- Ohne Netz gibt es nach drei Fehlversuchen **keinen** Offline-Puffer auf dem Shelly – der Punkt geht verloren.
- Intervalle bis 120 s werden gleichmäßig auf Stunden verteilt; größere Lücken werden ausgeschlossen und sind nach der Bereinigung nicht rekonstruierbar.
- Ein Neustart oder Zählerreset wird nicht in jedem Fall erkannt (Uptime-/Zählervergleich ist nur ein Indikator).
- Rohdaten werden nach der Verdichtung gelöscht: keine Neuberechnung alter Stunden, keine minutengenauen Altdiagramme.
- Messpunkte in bereits finalisierten Stunden werden abgewiesen (SQLSTATE `22023`).
- Geräte ohne neue Werte erzeugen weiter `invalid`-Stunden; eine Deaktivierungsfunktion fehlt.
- Eine Umbenennung in `devices` wirkt auch auf historische Daten.
- Bei fehlgeschlagenem Cron wächst der Puffer; ein Monitoring ist nicht enthalten.
- Auf wenige Geräte ausgelegt (Tabellenlock bei der Verdichtung).
- Keine Tarifverwaltung und keine fertige Tageskosten-Funktion.
- Keine Schaltung von Geräten durch die KI.

## Speicherbedarf (Supabase Free, 500 MB)

Drei Geräte erzeugen bei Minutenmessung rund 129.600 Rohdatensätze pro 30 Tage, dauerhaft aber nur 26.280 Stundenzeilen pro Jahr (grob ca. 5 MB/Jahr, tatsächlich messen). `DELETE` schafft wiederverwendbaren Platz, schrumpft Dateien aber nicht sofort. Tariflimits ändern sich – vor Veröffentlichung auf [supabase.com/pricing](https://supabase.com/pricing) prüfen.

## Quellen

- [Shelly HTTP](https://shelly-api-docs.shelly.cloud/gen2/ComponentsAndServices/HTTP/) · [Switch](https://shelly-api-docs.shelly.cloud/gen2/ComponentsAndServices/Switch/) · [Sys](https://shelly-api-docs.shelly.cloud/gen2/ComponentsAndServices/Sys/)
- [Supabase API](https://supabase.com/docs/guides/api) · [Functions](https://supabase.com/docs/guides/database/functions) · [RLS](https://supabase.com/docs/guides/database/postgres/row-level-security) · [API-Keys](https://supabase.com/docs/guides/getting-started/api-keys) · [Cron](https://supabase.com/docs/guides/cron) · [MCP](https://supabase.com/docs/guides/ai-tools/mcp)
