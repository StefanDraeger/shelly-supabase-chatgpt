-- ============================================================
-- 05_cron_job.sql  –  Stündlichen Verdichtungs-Job einrichten
-- ============================================================
-- Voraussetzung: 04_hourly_aggregation.sql wurde ausgeführt.
-- Der Job läuft jede Stunde zu Minute 5 (UTC).
-- ============================================================

create extension if not exists pg_cron;

select cron.schedule(
  'shelly-stundenverdichtung',
  '5 * * * *',
  'select shelly_private.aggregate_hourly();'
);

-- Job kontrollieren
select jobid, jobname, schedule, active, username, command
from cron.job
where jobname = 'shelly-stundenverdichtung';

-- Laufhistorie (die letzten 10 Läufe)
select r.jobid, r.status, r.start_time, r.end_time, r.return_message
from cron.job_run_details r
join cron.job j using (jobid)
where j.jobname = 'shelly-stundenverdichtung'
order by r.start_time desc
limit 10;

-- Manuelles Nachholen (VERÄNDERT Daten und löscht verarbeitete Minutenwerte!):
-- select shelly_private.aggregate_hourly();
