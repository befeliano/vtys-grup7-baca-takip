-- Günlük hatırlatma e-postası zamanlaması (FR-65, NFR-19) — Supabase pg_cron + pg_net ile.
-- Önce: eposta-gonder fonksiyonu yayımlanmış ve EPOSTA_SAGLAYICI / BREVO_API_KEY / GONDEREN_EPOSTA sırları girilmiş olmalı.
-- Supabase > Database > Extensions'tan pg_cron ve pg_net açılır, sonra bu dosya SQL Editor'de bir kez çalıştırılır.
-- <ANAHTAR> yerine Project Settings > API'deki anon (JWT) anahtarını yazın; parola ya da service_role anahtarı YAZMAYIN.
-- (Alternatif: Supabase > Integrations > Cron ekranında "Supabase Edge Function" türünde aynı zamanlamayı kurmak.)
select cron.schedule(
  'baca-takip-hatirlatma',
  '0 6 * * *',                         -- her gün 06:00 UTC = 09:00 Türkiye
  $$ select net.http_post(
       url     := 'https://vtlmpyskywzcqjwigtba.supabase.co/functions/v1/eposta-gonder',
       headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer <ANAHTAR>'),
       body    := '{}'::jsonb) $$);
-- Kontrol: select * from cron.job;  Son çalışmalar: select * from cron.job_run_details order by start_time desc limit 5;
