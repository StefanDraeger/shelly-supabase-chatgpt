// Shelly Plug S Gen3 -> Supabase (Version 1.0)
// Voraussetzung: public.ingest_measurement aus sql/02_ingest_measurement.sql
//
// Einrichtung:
//  1. Shelly-Weboberfläche -> Scripts -> neues Script anlegen
//  2. Diesen Code einfügen und die drei HIER_/DEIN-Werte unten ersetzen
//  3. Speichern, starten und "Run on startup" aktivieren
//
// WICHTIG: Die konfigurierte Kopie niemals veröffentlichen (Schlüssel!).
let CONFIG = {
  url: 'https://DEIN-PROJEKT-REF.supabase.co/rest/v1/rpc/ingest_measurement',
  publishableKey: 'HIER_PUBLISHABLE_KEY_EINTRAGEN',
  deviceToken: 'HIER_GERAETE_SCHREIBSCHLUESSEL_EINTRAGEN',
  intervalMs: 60000,
  timeoutSeconds: 12,
  maxAttempts: 3,
  retryMs: 5000
};

let pendingBody = null;
let attempts = 0;
let deviceId = Shelly.getDeviceInfo().id;

function validNumber(value) {
  return typeof value === 'number' && value >= 0 && value < Infinity;
}

function pad2(value) {
  if (value < 10) return '0' + value;
  return '' + value;
}

// UTC-Zeitstempel ohne Abhängigkeit von Date-Unterstützung auf dem Gerät
function utcTimestamp(epoch) {
  let seconds = Math.floor(epoch);
  let days = Math.floor(seconds / 86400);
  let daySeconds = seconds % 86400;
  let year = 1970;
  let leap = false;
  let yearDays = 365;
  while (true) {
    leap = year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
    yearDays = leap ? 366 : 365;
    if (days < yearDays) break;
    days -= yearDays;
    year++;
  }
  let monthDays = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  if (leap) monthDays[1] = 29;
  let month = 0;
  while (days >= monthDays[month]) {
    days -= monthDays[month];
    month++;
  }
  return '' + year + '-' + pad2(month + 1) + '-' + pad2(days + 1) +
    'T' + pad2(Math.floor(daySeconds / 3600)) + ':' +
    pad2(Math.floor(daySeconds / 60) % 60) + ':' +
    pad2(daySeconds % 60) + 'Z';
}

function finish() {
  pendingBody = null;
  attempts = 0;
}

function retryOrDrop() {
  if (attempts < CONFIG.maxAttempts) {
    print('Erneuter Versuch in 5 Sekunden.');
    Timer.set(CONFIG.retryMs, false, sendPending);
  } else {
    print('Messpunkt nach 3 Versuchen verworfen.');
    finish();
  }
}

function onResponse(result, errorCode, errorMessage) {
  if (errorCode !== 0 || result === null || result === undefined) {
    // Keine Requests, Token oder rohen Antworten ausgeben.
    print('Transportfehler, RPC-Code:', errorCode);
    retryOrDrop();
    return;
  }

  let code = result.code;
  if (code >= 200 && code < 300) {
    let answer = null;
    try {
      answer = JSON.parse(result.body);
    } catch (e) {
      print('Antwort ist kein gueltiges JSON.');
    }
    if (answer !== null && answer.accepted === true) {
      if (answer.inserted === true) print('OK: Messpunkt gespeichert.');
      else print('OK: Messpunkt bereits vorhanden.');
      finish();
    } else {
      print('Unerwartete Antwort trotz HTTP', code);
      retryOrDrop();
    }
    return;
  }

  print('Supabase HTTP-Status:', code);
  if (code === 408 || code === 429 || code >= 500) {
    retryOrDrop();
  } else {
    print('Anfrage abgewiesen: Konfiguration und RPC pruefen.');
    finish();
  }
}

function sendPending() {
  if (pendingBody === null) return;
  attempts++;
  Shelly.call('HTTP.Request', {
    method: 'POST',
    url: CONFIG.url,
    timeout: CONFIG.timeoutSeconds,
    ssl_ca: null, // Eingebaute HTTPS-Zertifikatsprüfung bleibt aktiv.
    headers: {
      'Content-Type': 'application/json',
      'apikey': CONFIG.publishableKey
    },
    body: pendingBody
  }, onResponse);
}

function sample() {
  if (pendingBody !== null) {
    print('Vorherige Uebertragung laeuft; Messintervall ausgelassen.');
    return;
  }
  let sys = Shelly.getComponentStatus('sys');
  let sw = Shelly.getComponentStatus('switch', 0);
  if (sys === null || sys === undefined ||
      !validNumber(sys.unixtime) ||
      sys.unixtime < 1704067200 || sys.unixtime >= 4102444800) {
    print('Warte auf gueltige Systemzeit (2024 bis 2099).');
    return;
  }
  if (sw === null || sw === undefined ||
      !validNumber(sw.apower) ||
      sw.aenergy === null || sw.aenergy === undefined ||
      !validNumber(sw.aenergy.total)) {
    print('Keine gueltigen Leistungs-/Energiewerte verfuegbar.');
    return;
  }
  let uptime = null;
  if (validNumber(sys.uptime)) uptime = Math.floor(sys.uptime);
  let timestamp = utcTimestamp(sys.unixtime);
  pendingBody = JSON.stringify({
    p_device_id: deviceId,
    p_token: CONFIG.deviceToken,
    p_measured_at: timestamp,
    p_power_w: sw.apower,          // Momentanleistung in W
    p_energy_wh: sw.aenergy.total, // Zählerstand in Wh
    p_uptime_s: uptime
  });
  attempts = 0;
  print('Messung:', timestamp, '| W:', sw.apower, '| Wh:', sw.aenergy.total);
  sendPending();
}

if (CONFIG.publishableKey.indexOf('HIER_') === 0 ||
    CONFIG.deviceToken.length !== 64) {
  print('Bitte Publishable Key und 64-stelligen Geraete-Schluessel eintragen.');
} else {
  print('Supabase-Logger gestartet fuer', deviceId);
  Timer.set(CONFIG.intervalMs, true, sample);
  sample();
}
