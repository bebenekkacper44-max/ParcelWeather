create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

select vault.create_secret(
  'https://YOUR_PROJECT_REF.supabase.co',
  'parcelweather_project_url'
);

select vault.create_secret(
  'REPLACE_WITH_THE_SAME_CRON_SECRET_SET_ON_THE_EDGE_FUNCTION',
  'parcelweather_cron_secret'
);

select cron.schedule(
  'parcelweather-send-daily-weather',
  '* * * * *',
  $$
    select net.http_post(
      url := (
        select decrypted_secret
        from vault.decrypted_secrets
        where name = 'parcelweather_project_url'
      ) || '/functions/v1/send-daily-weather',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || (
          select decrypted_secret
          from vault.decrypted_secrets
          where name = 'parcelweather_cron_secret'
        )
      ),
      body := '{}'::jsonb
    );
  $$
);