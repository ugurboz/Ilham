-- Canlı projede bir kez çalıştırılır (SQL Editor). <PROJE> ve <CRON_SECRET> değerleri Vault'tan okunur;
-- gizli anahtar bu dosyaya yazılmaz. Önce: select vault.create_secret('<rastgele 48+ karakter>', 'cron_secret');
--                                      select vault.create_secret('https://<PROJE>.supabase.co', 'project_url');
create extension if not exists pg_cron;
create extension if not exists pg_net;

select cron.schedule('ilham-publish-feed', '*/5 * * * *', $$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url') || '/functions/v1/publish-feed',
    headers := jsonb_build_object('x-cron-secret',
      (select decrypted_secret from vault.decrypted_secrets where name = 'cron_secret'))
  );
$$);

select cron.schedule('ilham-send-push', '* * * * *', $$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url') || '/functions/v1/send-push',
    headers := jsonb_build_object('x-cron-secret',
      (select decrypted_secret from vault.decrypted_secrets where name = 'cron_secret'))
  );
$$);
