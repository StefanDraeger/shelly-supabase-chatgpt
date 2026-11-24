# ChatGPT mit Supabase verbinden (MCP)

ChatGPT liest die Daten über den **offiziellen Supabase-MCP-Connector**. Ein eigener MCP-Server ist nicht nötig. Der Geräte-Schreibschlüssel wird dafür **nicht** gebraucht – die Anmeldung läuft über dein Supabase-Konto (OAuth).

## Empfohlene Read-only-URL

```text
https://mcp.supabase.com/mcp?project_ref=DEIN-PROJEKT-REF&read_only=true&features=database
```

> „Verbunden“ heißt nicht automatisch „technisch read-only“. Prüfe die Einstellungen deines Clients. Bei normalen Verbrauchsfragen darf ChatGPT weder Schema noch Rechte ändern.

## Beispielfragen

- „Wie hoch ist die aktuelle Leistung meiner Arbeitsplatz-Steckdose?“
- „Was hat der Arbeitsplatz in der letzten vollen Stunde verbraucht?“
- „Zeig mir den Verbrauch der letzten 24 Stunden als Diagramm.“
- „Was kostet das bei 0,35 € pro kWh?“

## Regeln für gute Antworten (als Hinweis an ChatGPT)

- Nur lesende Abfragen.
- „Letzte volle Stunde“ als konkretes Zeitfenster nennen. Zwischen voller Stunde und Minute 5 ist sie evtl. noch nicht archiviert.
- „Letzte 60 Minuten“ ist ein rollendes Fenster, nicht die letzte volle Stunde.
- Aktuelle Leistung stammt aus dem jüngsten Pufferwert (etwa minutenaktuell) – Alter des Werts nennen.
- **W** (Leistung) und **kWh** (Energie) unterscheiden, nicht „kW/h“.
- Teilstunden nicht hochrechnen, außer als ausdrücklich gekennzeichnete Prognose.
- `status` und `energy_estimated` beachten; `NULL` ist nicht „0 Verbrauch“.
- Nicht behaupten, das ganze Zimmer zu messen, wenn nur eine Steckdose misst.
- Den Strompreis nicht als gespeicherten Tarif behandeln.

## Starttext für einen neuen Chat

> Mein Shelly Plug S Gen3 sendet alle 60 Sekunden über eine tokenprüfende Supabase-RPC Messwerte in einen Minutenpuffer. Ein Cron-Job verdichtet sie stündlich und löscht verarbeitete Minutenwerte. Du greifst über Supabase-MCP lesend zu. Ändere keine Daten, Schlüssel oder Rechte. Beziehe aktuelle Werte aus der Datenbank, kennzeichne Teilstunden und Schätzungen und behandle Gesprächspreise nicht als Tarif.

## Hinweis zu Video und Audio

Die OpenAI-Servicebedingungen beschränken die ChatGPT-Voice-Ausgabe auf nichtkommerzielle Nutzung. Wenn du Videos veröffentlichst, prüfe die aktuellen Bedingungen ([Service Terms](https://openai.com/policies/service-terms/), [Sharing & Publication Policy](https://openai.com/policies/sharing-publication-policy/)). Eine sichere Alternative: eigene gesprochene Frage plus sichtbare ChatGPT-Textantwort. Entferne Schlüssel aus Screenshots.
