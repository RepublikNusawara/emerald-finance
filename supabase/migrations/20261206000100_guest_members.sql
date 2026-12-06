-- Guest members: add someone to a group by name only (no account, no email).
--
-- A guest is a normal row in group_members (is_guest = true) whose user_id is
-- the id of a group_guests row, so every existing balance / split / payment
-- rule works unchanged. Any member can add, rename or remove guests.
-- A guest can later be claimed by a real account through a one-time link:
-- all of the guest's expenses, shares and payments move to that account.

-- ---------------------------------------------------------------- Schema
create table public.group_guests (
  id               uuid primary key default gen_random_uuid(),
  group_id         uuid not null references public.groups (id) on delete cascade,
  name             text not null check (char_length(name) between 1 and 60),
  created_by       uuid references auth.users (id) on delete set null,
  created_at       timestamptz not null default now(),
  claim_token      text unique,
  claim_expires_at timestamptz,
  claim_created_by uuid references auth.users (id) on delete set null,
  claimed_by       uuid references auth.users (id) on delete set null,
  claimed_at       timestamptz
);
create index group_guests_group_idx on public.group_guests (group_id);
create index group_guests_created_by_idx on public.group_guests (created_by);
create index group_guests_claim_created_by_idx on public.group_guests (claim_created_by);
create index group_guests_claimed_by_idx on public.group_guests (claimed_by);

alter table public.group_guests enable row level security;
create policy "Members read guests" on public.group_guests
  for select to authenticated using (public.is_group_member(group_id));
revoke all on public.group_guests from anon, authenticated;
grant select on public.group_guests to authenticated;

-- Guest ids are not auth users, so the FK goes; a trigger keeps the old
-- "remove memberships when an account is deleted" behaviour.
alter table public.group_members drop constraint if exists group_members_user_id_fkey;
alter table public.group_members add column if not exists is_guest boolean not null default false;
alter table public.group_members add constraint group_members_guest_is_member
  check (not is_guest or role = 'member');

create or replace function public._on_auth_user_deleted()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.group_members where user_id = old.id and not is_guest;
  return old;
end;
$$;
revoke execute on function public._on_auth_user_deleted() from public, anon, authenticated;

drop trigger if exists on_auth_user_deleted_groups on auth.users;
create trigger on_auth_user_deleted_groups
  after delete on auth.users
  for each row execute function public._on_auth_user_deleted();

-- Names for guests (also after they were removed from the group).
create or replace function public._display_name(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select coalesce(nullif(p.full_name, ''), nullif(split_part(coalesce(p.email, ''), '@', 1), ''))
       from public.profiles p where p.id = p_user),
    (select gg.name from public.group_guests gg where gg.id = p_user),
    'Member')
$$;

create or replace function public._clean_name(p_name text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare nm text := btrim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g'));
begin
  if nm = '' or char_length(nm) > 60 then
    raise exception 'Enter a name (1–60 characters)' using errcode = '22023';
  end if;
  return nm;
end;
$$;

-- ---------------------------------------------------------------- Guests
create or replace function public.add_guest_member(p_group uuid, p_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  nm text := public._clean_name(p_name);
  gid uuid;
begin
  perform public._require_member(p_group);
  perform public._lock_group(p_group);
  if exists (select 1 from public.group_members
              where group_id = p_group and lower(display_name) = lower(nm)) then
    raise exception 'A member with this name already exists' using errcode = '23505';
  end if;
  insert into public.group_guests (group_id, name, created_by)
  values (p_group, nm, u)
  returning id into gid;
  insert into public.group_members (group_id, user_id, role, display_name, is_guest)
  values (p_group, gid, 'member', nm, true);
  return gid;
end;
$$;

create or replace function public.rename_guest_member(p_group uuid, p_guest uuid, p_name text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare nm text := public._clean_name(p_name);
begin
  perform public._require_member(p_group);
  perform public._lock_group(p_group);
  if not exists (select 1 from public.group_members
                  where group_id = p_group and user_id = p_guest and is_guest) then
    raise exception 'Guest not found' using errcode = '42501';
  end if;
  if exists (select 1 from public.group_members
              where group_id = p_group and user_id <> p_guest and lower(display_name) = lower(nm)) then
    raise exception 'A member with this name already exists' using errcode = '23505';
  end if;
  update public.group_guests set name = nm where id = p_guest;
  update public.group_members set display_name = nm where group_id = p_group and user_id = p_guest;
end;
$$;

-- One link per guest (valid 14 days); opening it lets a signed-in user take
-- over the guest's records.
create or replace function public.create_guest_claim(p_group uuid, p_guest uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  gg record;
begin
  perform public._require_member(p_group);
  if not exists (select 1 from public.group_members
                  where group_id = p_group and user_id = p_guest and is_guest) then
    raise exception 'Guest not found' using errcode = '42501';
  end if;
  select * into gg from public.group_guests where id = p_guest for update;
  if gg.claim_token is not null and gg.claim_expires_at > now() then
    return gg.claim_token;
  end if;
  update public.group_guests
     set claim_token = replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''),
         claim_expires_at = now() + interval '14 days',
         claim_created_by = u
   where id = p_guest
  returning claim_token into gg.claim_token;
  return gg.claim_token;
end;
$$;

-- Moves everything from a guest to a real user (who may already be a member).
create or replace function public._claim_guest(p_guest uuid, p_user uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  gg record;
  already boolean;
begin
  select * into gg from public.group_guests where id = p_guest;
  if not found then
    raise exception 'Invitation is invalid or has expired' using errcode = '22023';
  end if;
  perform public._lock_group(gg.group_id);
  select * into gg from public.group_guests where id = p_guest for update;
  if gg.claimed_by is not null or not exists (
       select 1 from public.group_members where group_id = gg.group_id and user_id = p_guest and is_guest) then
    raise exception 'Invitation is invalid or has expired' using errcode = '22023';
  end if;
  already := exists (select 1 from public.group_members where group_id = gg.group_id and user_id = p_user);

  -- Shares: where both had a share in one expense, add them together.
  update public.group_expense_splits su
     set share_amount = su.share_amount + sg.share_amount,
         input_value = case when su.input_value is null or sg.input_value is null then null
                            else su.input_value + sg.input_value end
    from public.group_expense_splits sg
   where sg.expense_id = su.expense_id and sg.user_id = p_guest and su.user_id = p_user;
  delete from public.group_expense_splits sg
   where sg.group_id = gg.group_id and sg.user_id = p_guest
     and exists (select 1 from public.group_expense_splits su
                  where su.expense_id = sg.expense_id and su.user_id = p_user);
  update public.group_expense_splits set user_id = p_user
   where group_id = gg.group_id and user_id = p_guest;

  update public.group_expenses set paid_by = p_user
   where group_id = gg.group_id and paid_by = p_guest;

  -- Payments between the guest and this user become payments to oneself;
  -- they cancel out, so they are removed (balances stay the same).
  delete from public.group_payments
   where group_id = gg.group_id
     and ((from_user = p_guest and to_user = p_user) or (from_user = p_user and to_user = p_guest));
  update public.group_payments set from_user = p_user where group_id = gg.group_id and from_user = p_guest;
  update public.group_payments set to_user = p_user where group_id = gg.group_id and to_user = p_guest;

  if already then
    delete from public.group_members where group_id = gg.group_id and user_id = p_guest;
  else
    update public.group_members
       set user_id = p_user, is_guest = false,
           display_name = public._display_name(p_user),
           avatar_url = (select avatar_url from public.profiles where id = p_user)
     where group_id = gg.group_id and user_id = p_guest;
  end if;

  update public.group_guests
     set claimed_by = p_user, claimed_at = now(), claim_token = null, claim_expires_at = null
   where id = p_guest;
  return gg.group_id;
end;
$$;

-- ---------------------------------------------------------------- Invitations
create or replace function public.preview_invitation(p_token text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  inv record;
  gg record;
  g record;
  em text;
begin
  select * into inv from public.group_invitations where token = p_token;
  if found and inv.expires_at >= now() then
    select * into g from public.groups where id = inv.group_id;
    em := inv.email;
    if em is not null and auth.uid() is null then
      em := left(em, 1) || '***' || substring(em from position('@' in em));
    end if;
    return jsonb_build_object(
      'valid', true,
      'group_id', g.id,
      'name', g.name,
      'type', g.type,
      'currency', g.currency,
      'member_count', (select count(*) from public.group_members where group_id = g.id),
      'invited_by', public._display_name(inv.invited_by),
      'email', em,
      'guest_name', null,
      'already_member', auth.uid() is not null and exists (
        select 1 from public.group_members where group_id = g.id and user_id = auth.uid())
    );
  end if;

  select * into gg from public.group_guests
   where claim_token = p_token and claim_expires_at > now() and claimed_by is null;
  if not found or not exists (select 1 from public.group_members
                               where group_id = gg.group_id and user_id = gg.id and is_guest) then
    return jsonb_build_object('valid', false);
  end if;
  select * into g from public.groups where id = gg.group_id;
  return jsonb_build_object(
    'valid', true,
    'group_id', g.id,
    'name', g.name,
    'type', g.type,
    'currency', g.currency,
    'member_count', (select count(*) from public.group_members where group_id = g.id),
    'invited_by', case when gg.claim_created_by is null then null else public._display_name(gg.claim_created_by) end,
    'email', null,
    'guest_name', gg.name,
    'already_member', auth.uid() is not null and exists (
      select 1 from public.group_members where group_id = g.id and user_id = auth.uid())
  );
end;
$$;

create or replace function public.accept_invitation(p_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  inv record;
  gid uuid;
  my_email text;
begin
  select * into inv from public.group_invitations where token = p_token;
  if found then
    if inv.expires_at < now() then
      raise exception 'Invitation is invalid or has expired' using errcode = '22023';
    end if;
    if inv.email is not null then
      select lower(email) into my_email from auth.users where id = u;
      if my_email is distinct from lower(inv.email) then
        raise exception 'This invitation was sent to a different email' using errcode = '42501';
      end if;
    end if;
    perform public._join(inv.group_id, u);
    if inv.email is not null then
      delete from public.group_invitations where id = inv.id;
    end if;
    return inv.group_id;
  end if;

  select id into gid from public.group_guests
   where claim_token = p_token and claim_expires_at > now() and claimed_by is null;
  if gid is null then
    raise exception 'Invitation is invalid or has expired' using errcode = '22023';
  end if;
  return public._claim_guest(gid, u);
end;
$$;

-- ---------------------------------------------------------------- Membership
-- Any member may remove a guest; only the owner may remove a real member.
create or replace function public.remove_member(p_group uuid, p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := public._require_member(p_group);
  guest boolean;
begin
  select is_guest into guest from public.group_members where group_id = p_group and user_id = p_user;
  if guest is null then
    raise exception 'Member not found' using errcode = '42501';
  end if;
  if not guest and r <> 'owner' then
    raise exception 'Only the group owner can remove members' using errcode = '42501';
  end if;
  if p_user = auth.uid() then
    raise exception 'Use leave group instead' using errcode = '22023';
  end if;
  if public._has_open_balance(p_group, p_user) then
    raise exception 'This member still has unsettled balances' using errcode = '23514';
  end if;
  delete from public.group_members where group_id = p_group and user_id = p_user;
  if guest then
    update public.group_guests set claim_token = null, claim_expires_at = null where id = p_user;
  end if;
end;
$$;

-- Ownership only passes to a real member; a group with no real member left is removed.
create or replace function public.leave_group(p_group uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  r text := public._require_member(p_group);
  heir uuid;
begin
  if public._has_open_balance(p_group, u) then
    raise exception 'Settle your balances before leaving the group' using errcode = '23514';
  end if;
  delete from public.group_members where group_id = p_group and user_id = u;
  select user_id into heir from public.group_members
   where group_id = p_group and not is_guest order by joined_at limit 1;
  if heir is null then
    delete from public.groups where id = p_group;  -- last real member left
  elsif r = 'owner' then
    update public.group_members set role = 'owner' where group_id = p_group and user_id = heir;
  end if;
end;
$$;

create or replace function public.delete_own_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  blockers jsonb;
  m record;
  heir uuid;
begin
  if uid is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;
  blockers := public.account_deletion_blockers();
  if jsonb_array_length(blockers) > 0 then
    raise exception 'Settle your group balances before deleting your account (%)',
      (select string_agg(x->>'name', ', ') from jsonb_array_elements(blockers) x)
      using errcode = '23514';
  end if;

  for m in select group_id, role from public.group_members where user_id = uid and not is_guest loop
    perform public._lock_group(m.group_id);
    delete from public.group_members where group_id = m.group_id and user_id = uid;
    select user_id into heir from public.group_members
     where group_id = m.group_id and not is_guest order by joined_at limit 1;
    if heir is null then
      delete from public.groups where id = m.group_id;
    elsif m.role = 'owner' then
      update public.group_members set role = 'owner' where group_id = m.group_id and user_id = heir;
    end if;
  end loop;

  delete from auth.users where id = uid;
end;
$$;

-- ---------------------------------------------------------------- Payments
-- Payments that involve a guest can be recorded by any member. A payment TO a
-- guest is confirmed at once (a guest cannot confirm); a payment from a guest
-- to a real member still waits for that member's confirmation.
create or replace function public.record_payment(
  p_group uuid, p_from uuid, p_to uuid, p_amount numeric, p_method text,
  p_note text default null, p_proof_path text default null, p_client_ref uuid default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  g record;
  dec int;
  existing uuid;
  bf record;
  bt record;
  owed numeric;
  credit numeric;
  pid uuid;
  fg boolean;
  tg boolean;
  auto boolean;
begin
  perform public._require_member(p_group);
  perform public._lock_group(p_group);

  if p_client_ref is not null then
    select id into existing from public.group_payments where group_id = p_group and client_ref = p_client_ref;
    if found then return existing; end if;  -- retried request: no duplicate
  end if;

  if p_from = p_to then
    raise exception 'Choose two different members' using errcode = '22023';
  end if;
  select is_guest into fg from public.group_members where group_id = p_group and user_id = p_from;
  select is_guest into tg from public.group_members where group_id = p_group and user_id = p_to;
  if fg is null or tg is null then
    raise exception 'Both people must be group members' using errcode = '22023';
  end if;
  if u <> p_from and u <> p_to and not (fg or tg) then
    raise exception 'Only the payer or the receiver can record this payment' using errcode = '42501';
  end if;

  select * into g from public.groups where id = p_group;
  dec := public.currency_decimals(g.currency);
  if p_amount is null or p_amount <= 0 or round(p_amount, dec) <> p_amount then
    raise exception 'Invalid amount' using errcode = '22023';
  end if;
  if p_method not in ('cash', 'bank_transfer', 'e_wallet', 'card', 'other') then
    raise exception 'Unknown payment method' using errcode = '22023';
  end if;
  if p_proof_path is not null and split_part(p_proof_path, '/', 1) <> p_group::text then
    raise exception 'Invalid proof' using errcode = '23514';
  end if;

  select * into bf from public._group_balances(p_group) b where b.user_id = p_from;
  select * into bt from public._group_balances(p_group) b where b.user_id = p_to;
  owed := -(coalesce(bf.net, 0) + coalesce(bf.pending_out, 0) - coalesce(bf.pending_in, 0));
  credit := coalesce(bt.net, 0) + coalesce(bt.pending_out, 0) - coalesce(bt.pending_in, 0);
  if owed <= 0 or credit <= 0 then
    raise exception 'Nothing to settle between these members' using errcode = '23514';
  end if;
  if p_amount > least(owed, credit) then
    raise exception 'Payment exceeds the outstanding balance (max %)', least(owed, credit) using errcode = '23514';
  end if;

  auto := u = p_to or tg;  -- the receiver's word (or a guest receiver) confirms it
  insert into public.group_payments
    (group_id, from_user, to_user, amount, currency, method, note, proof_path, status,
     recorded_by, responded_by, responded_at, client_ref)
  values
    (p_group, p_from, p_to, p_amount, g.currency, p_method, nullif(trim(p_note), ''), p_proof_path,
     case when auto then 'confirmed' else 'pending' end,
     u,
     case when auto then u end,
     case when auto then now() end,
     p_client_ref)
  returning id into pid;
  return pid;
end;
$$;

-- ---------------------------------------------------------------- Read model
create or replace function public.group_overview(p_group uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  r text := public._require_member(p_group);
  g record;
  plan jsonb;
  result jsonb;
begin
  select * into g from public.groups where id = p_group;
  plan := public._settlement_plan(p_group, true);

  select jsonb_build_object(
    'group', jsonb_build_object(
      'id', g.id, 'name', g.name, 'description', g.description, 'type', g.type,
      'currency', g.currency, 'image_path', g.image_path, 'created_at', g.created_at,
      'my_role', r),
    'me', u,
    'member_count', (select count(*) from public.group_members where group_id = p_group),
    'total_expenses', coalesce((select sum(amount) from public.group_expenses where group_id = p_group), 0),
    'expense_count', (select count(*) from public.group_expenses where group_id = p_group),
    'members', coalesce((
      select jsonb_agg(jsonb_build_object(
               'user_id', b.user_id,
               'name', coalesce(m.display_name, public._display_name(b.user_id)),
               'avatar_url', m.avatar_url,
               'role', coalesce(m.role, 'former'),
               'is_guest', coalesce(m.is_guest, exists (select 1 from public.group_guests x where x.id = b.user_id)),
               'joined_at', m.joined_at,
               'paid', b.paid, 'share', b.share, 'sent', b.sent, 'received', b.received,
               'pending_out', b.pending_out, 'pending_in', b.pending_in, 'net', b.net)
             order by m.joined_at nulls last)
        from public._group_balances(p_group) b
        left join public.group_members m on m.group_id = p_group and m.user_id = b.user_id
       where m.user_id is not null or b.net <> 0), '[]'::jsonb),
    'suggestions', plan,
    'my_owe', coalesce((select sum((x->>'amount')::numeric) from jsonb_array_elements(plan) x
                         where (x->>'from')::uuid = u), 0),
    'my_owed', coalesce((select sum((x->>'amount')::numeric) from jsonb_array_elements(plan) x
                          where (x->>'to')::uuid = u), 0),
    'payments', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.created_at desc)
        from (
          select p.id, p.from_user, p.to_user, p.amount, p.currency, p.method, p.note, p.proof_path,
                 p.status, p.recorded_by, p.responded_at, p.response_note, p.created_at
            from public.group_payments p
           where p.group_id = p_group
           order by p.created_at desc
           limit 100) x), '[]'::jsonb),
    'recent', coalesce((
      select jsonb_agg(x order by x.occurred_on desc, x.created_at desc)
        from (
          select e.id, e.description, e.amount, e.currency, e.paid_by, e.occurred_on, e.created_at,
                 e.split_method, e.receipt_path is not null as has_receipt,
                 c.slug as category_slug, c.name as category_name, c.icon as category_icon,
                 (select share_amount from public.group_expense_splits s where s.expense_id = e.id and s.user_id = u) as my_share
            from public.group_expenses e
            left join public.transaction_categories c on c.id = e.category_id
           where e.group_id = p_group
           order by e.occurred_on desc, e.created_at desc
           limit 30) x), '[]'::jsonb),
    'invitations', coalesce((
      select jsonb_agg(jsonb_build_object('id', i.id, 'token', i.token, 'email', i.email,
                                          'expires_at', i.expires_at) order by i.created_at desc)
        from public.group_invitations i
       where i.group_id = p_group and i.expires_at > now()), '[]'::jsonb)
  ) into result;
  return result;
end;
$$;

-- ---------------------------------------------------------------- Grants
revoke execute on function public._clean_name(text) from public, anon, authenticated;
revoke execute on function public._claim_guest(uuid, uuid) from public, anon, authenticated;
revoke execute on function public._display_name(uuid) from public, anon, authenticated;
do $$
declare f text;
begin
  foreach f in array array[
    'public.add_guest_member(uuid, text)',
    'public.rename_guest_member(uuid, uuid, text)',
    'public.create_guest_claim(uuid, uuid)',
    'public.accept_invitation(text)',
    'public.remove_member(uuid, uuid)',
    'public.leave_group(uuid)',
    'public.delete_own_account()',
    'public.record_payment(uuid, uuid, uuid, numeric, text, text, text, uuid)',
    'public.group_overview(uuid)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
revoke execute on function public.preview_invitation(text) from public;
grant execute on function public.preview_invitation(text) to anon, authenticated;
