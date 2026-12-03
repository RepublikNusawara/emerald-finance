-- Stage 12 — application error monitoring. The app reports uncaught errors
-- here (insert-only for signed-in users; nobody can read them via the API —
-- review in the Supabase dashboard / SQL). Rate-limited per user.
create table public.client_errors (
  id bigint generated always as identity primary key,
  user_id uuid default auth.uid(),
  created_at timestamptz not null default now(),
  app_version text check (char_length(app_version) <= 40),
  platform text check (char_length(platform) <= 40),
  route text check (char_length(route) <= 200),
  message text not null check (char_length(message) <= 2000),
  stack text check (char_length(stack) <= 8000)
);
create index client_errors_created_idx on public.client_errors (created_at desc);
create index client_errors_user_idx on public.client_errors (user_id);
alter table public.client_errors enable row level security;

create policy "Report own errors" on public.client_errors for insert to authenticated
  with check (user_id = (select auth.uid()));
revoke all on public.client_errors from anon, authenticated;
grant insert (app_version, platform, route, message, stack) on public.client_errors to authenticated;

create or replace function public.limit_client_errors() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.client_errors
       where user_id = new.user_id and created_at > now() - interval '1 hour') >= 50 then
    return null;   -- silently drop floods
  end if;
  return new;
end; $$;
revoke execute on function public.limit_client_errors() from public, anon, authenticated;
create trigger client_errors_limit before insert on public.client_errors
  for each row execute function public.limit_client_errors();

-- Keep 90 days.
select cron.schedule('client-errors-retention', '17 3 * * *',
  $$delete from public.client_errors where created_at < now() - interval '90 days'$$);
