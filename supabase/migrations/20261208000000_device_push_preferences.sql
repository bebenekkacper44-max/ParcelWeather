create table public.device_push_preferences (
  fcm_token text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  enabled boolean not null default false,
  notification_hour smallint not null default 7 check (notification_hour between 0 and 23),
  notification_minute smallint not null default 0 check (notification_minute between 0 and 59),
  timezone_name text not null default 'UTC',
  latitude double precision,
  longitude double precision,
  location_name text,
  last_sent_local_date date,
  claimed_local_date date,
  claimed_until timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (not enabled or (latitude is not null and longitude is not null))
);

create index device_push_preferences_user_id_idx
  on public.device_push_preferences (user_id);

alter table public.device_push_preferences enable row level security;

create policy "Users manage their own push preferences"
  on public.device_push_preferences
  for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

grant select, insert, update, delete
  on public.device_push_preferences
  to authenticated;

create or replace function public.claim_due_weather_pushes()
returns setof public.device_push_preferences
language sql
security definer
set search_path = public, pg_temp
as $$
  with local_clock as (
    select
      preference.fcm_token,
      (now() at time zone preference.timezone_name)::date as local_date,
      extract(hour from now() at time zone preference.timezone_name)::integer * 60
        + extract(minute from now() at time zone preference.timezone_name)::integer as local_minute
    from public.device_push_preferences as preference
    where preference.enabled
  ),
  claimed as (
    update public.device_push_preferences as preference
    set
      claimed_local_date = local_clock.local_date,
      claimed_until = now() + interval '5 minutes',
      updated_at = now()
    from local_clock
    where preference.fcm_token = local_clock.fcm_token
      and preference.notification_hour * 60 + preference.notification_minute <= local_clock.local_minute
      and preference.last_sent_local_date is distinct from local_clock.local_date
      and (
        preference.claimed_local_date is distinct from local_clock.local_date
        or preference.claimed_until is null
        or preference.claimed_until < now()
      )
    returning preference.*
  )
  select * from claimed;
$$;

revoke all on function public.claim_due_weather_pushes() from public, anon, authenticated;
grant execute on function public.claim_due_weather_pushes() to service_role;