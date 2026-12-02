-- Stage 06 (1/2) — Shared expenses: tables, RLS, storage
-- Group money lives ONLY in group_* tables, never in personal transactions,
-- so a shared expense can never be double-counted as a personal expense.
-- Reads: RLS (members only). Writes: SECURITY DEFINER RPCs with explicit checks.

create or replace function public.currency_decimals(p_code text)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_code in ('IDR','JPY','KRW','VND','CLP','KHR','LAK','MMK','HUF','COP') then 0 else 2 end
$$;

create table public.groups (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (char_length(name) between 1 and 60),
  description text check (char_length(description) <= 280),
  type        text not null default 'friends'
                check (type in ('friends', 'family', 'couple', 'housemates', 'travel', 'office', 'custom')),
  currency    text not null check (currency ~ '^[A-Z]{3}$'),
  image_path  text check (char_length(image_path) <= 300),
  created_by  uuid not null references auth.users (id) on delete cascade,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table public.group_members (
  group_id     uuid not null references public.groups (id) on delete cascade,
  user_id      uuid not null references auth.users (id) on delete cascade,
  role         text not null default 'member' check (role in ('owner', 'member')),
  display_name text not null default '',
  avatar_url   text,
  joined_at    timestamptz not null default now(),
  primary key (group_id, user_id)
);
create index group_members_user_idx on public.group_members (user_id);

create table public.group_invitations (
  id          uuid primary key default gen_random_uuid(),
  group_id    uuid not null references public.groups (id) on delete cascade,
  token       text not null unique default replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''),
  email       text check (email is null or email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  invited_by  uuid not null references auth.users (id) on delete cascade,
  created_at  timestamptz not null default now(),
  expires_at  timestamptz not null default now() + interval '14 days'
);
create index group_invitations_group_idx on public.group_invitations (group_id);
create index group_invitations_email_idx on public.group_invitations (lower(email));
create index group_invitations_invited_by_idx on public.group_invitations (invited_by);

create table public.group_expenses (
  id           uuid primary key default gen_random_uuid(),
  group_id     uuid not null references public.groups (id) on delete cascade,
  description  text not null check (char_length(description) between 1 and 140),
  amount       numeric(18, 2) not null check (amount > 0),
  currency     text not null,
  paid_by      uuid not null references auth.users (id),
  occurred_on  date not null default current_date,
  category_id  uuid references public.transaction_categories (id) on delete set null,
  split_method text not null check (split_method in ('equal', 'exact', 'percentage', 'shares', 'selected')),
  notes        text check (char_length(notes) <= 500),
  receipt_path text check (char_length(receipt_path) <= 300),
  created_by   uuid not null references auth.users (id),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create index group_expenses_group_idx on public.group_expenses (group_id, occurred_on desc, created_at desc);
create index group_expenses_paid_by_idx on public.group_expenses (paid_by);
create index group_expenses_created_by_idx on public.group_expenses (created_by);
create index group_expenses_category_idx on public.group_expenses (category_id);

create table public.group_expense_splits (
  id           uuid primary key default gen_random_uuid(),
  expense_id   uuid not null references public.group_expenses (id) on delete cascade,
  group_id     uuid not null references public.groups (id) on delete cascade,
  user_id      uuid not null references auth.users (id),
  share_amount numeric(18, 2) not null check (share_amount >= 0),
  input_value  numeric(18, 4),
  is_settled   boolean not null default false,
  settled_at   timestamptz,
  settled_by   uuid references auth.users (id),
  unique (expense_id, user_id)
);
create index group_splits_group_idx on public.group_expense_splits (group_id);
create index group_splits_user_idx on public.group_expense_splits (user_id);
create index group_splits_settled_by_idx on public.group_expense_splits (settled_by);

create table public.group_expense_history (
  id          uuid primary key default gen_random_uuid(),
  group_id    uuid not null references public.groups (id) on delete cascade,
  expense_id  uuid,  -- kept after the expense is deleted
  action      text not null check (action in ('created', 'updated', 'deleted', 'settled', 'unsettled')),
  actor       uuid references auth.users (id) on delete set null,
  actor_name  text,
  detail      jsonb not null default '{}'::jsonb,
  created_at  timestamptz not null default now()
);
create index group_history_expense_idx on public.group_expense_history (expense_id, created_at);
create index group_history_group_idx on public.group_expense_history (group_id, created_at desc);
create index group_history_actor_idx on public.group_expense_history (actor);

-- Membership helper (definer → no RLS recursion).
create or replace function public.is_group_member(p_group uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.group_members
     where group_id = p_group and user_id = (select auth.uid())
  )
$$;

create or replace function public.is_group_member_text(p_folder text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_folder !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return false;
  end if;
  return public.is_group_member(p_folder::uuid);
end;
$$;

revoke execute on function public.is_group_member(uuid) from public, anon;
revoke execute on function public.is_group_member_text(text) from public, anon;
grant execute on function public.is_group_member(uuid) to authenticated;
grant execute on function public.is_group_member_text(text) to authenticated;

-- RLS: members can read; all writes go through RPCs.
alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table public.group_invitations enable row level security;
alter table public.group_expenses enable row level security;
alter table public.group_expense_splits enable row level security;
alter table public.group_expense_history enable row level security;

create policy "Members read group" on public.groups
  for select to authenticated using (public.is_group_member(id));
create policy "Members read members" on public.group_members
  for select to authenticated using (public.is_group_member(group_id));
create policy "Members read invitations" on public.group_invitations
  for select to authenticated using (public.is_group_member(group_id));
create policy "Members read expenses" on public.group_expenses
  for select to authenticated using (public.is_group_member(group_id));
create policy "Members read splits" on public.group_expense_splits
  for select to authenticated using (public.is_group_member(group_id));
create policy "Members read history" on public.group_expense_history
  for select to authenticated using (public.is_group_member(group_id));

revoke all on public.groups, public.group_members, public.group_invitations,
  public.group_expenses, public.group_expense_splits, public.group_expense_history
  from anon, authenticated;
grant select on public.groups, public.group_members, public.group_invitations,
  public.group_expenses, public.group_expense_splits, public.group_expense_history
  to authenticated;

-- Keep member display names in sync with profiles.
create or replace function public.sync_member_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.group_members
     set display_name = coalesce(nullif(new.full_name, ''), split_part(coalesce(new.email, ''), '@', 1)),
         avatar_url = new.avatar_url
   where user_id = new.id;
  return new;
end;
$$;
revoke execute on function public.sync_member_profile() from public, anon, authenticated;

create trigger profiles_sync_group_members
  after update of full_name, avatar_url on public.profiles
  for each row execute function public.sync_member_profile();

-- Realtime
alter table public.groups replica identity full;
alter table public.group_members replica identity full;
alter table public.group_invitations replica identity full;
alter table public.group_expenses replica identity full;
alter table public.group_expense_splits replica identity full;
alter publication supabase_realtime add table
  public.groups, public.group_members, public.group_invitations,
  public.group_expenses, public.group_expense_splits;

-- Storage: group-files/<group_id>/... readable & writable by members only.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('group-files', 'group-files', false, 10485760,
        array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'application/pdf'])
on conflict (id) do nothing;

create policy "Group members read files" on storage.objects for select to authenticated
  using (bucket_id = 'group-files' and public.is_group_member_text((storage.foldername(name))[1]));
create policy "Group members upload files" on storage.objects for insert to authenticated
  with check (bucket_id = 'group-files' and public.is_group_member_text((storage.foldername(name))[1]));
create policy "Group members update files" on storage.objects for update to authenticated
  using (bucket_id = 'group-files' and public.is_group_member_text((storage.foldername(name))[1]))
  with check (bucket_id = 'group-files' and public.is_group_member_text((storage.foldername(name))[1]));
create policy "Group members delete files" on storage.objects for delete to authenticated
  using (bucket_id = 'group-files' and public.is_group_member_text((storage.foldername(name))[1]));
