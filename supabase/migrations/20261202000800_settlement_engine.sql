-- Stage 07 — Smart settlement engine
--
-- Balances are derived on the server from what each member actually paid,
-- the share assigned to them, and CONFIRMED payments between members:
--   net = paid for expenses − own shares + confirmed payments sent − confirmed payments received
-- net > 0 → the member should receive money, net < 0 → the member owes.
-- Only confirmed payments change balances. All amounts are numeric (exact).

create table public.group_payments (
  id              uuid primary key default gen_random_uuid(),
  group_id        uuid not null references public.groups (id) on delete cascade,
  from_user       uuid not null references auth.users (id) on delete cascade,
  to_user         uuid not null references auth.users (id) on delete cascade,
  amount          numeric(18,2) not null check (amount > 0),
  currency        text not null check (currency ~ '^[A-Z]{3}$'),
  method          text not null check (method in ('cash', 'bank_transfer', 'e_wallet', 'card', 'other')),
  note            text check (char_length(note) <= 300),
  proof_path      text,
  status          text not null default 'pending'
                  check (status in ('pending', 'confirmed', 'rejected', 'cancelled')),
  recorded_by     uuid not null references auth.users (id) on delete cascade,
  responded_by    uuid references auth.users (id) on delete set null,
  responded_at    timestamptz,
  response_note   text check (char_length(response_note) <= 300),
  client_ref      uuid,
  created_at      timestamptz not null default now(),
  check (from_user <> to_user)
);

create index group_payments_group_idx on public.group_payments (group_id, created_at desc);
create index group_payments_from_idx on public.group_payments (from_user);
create index group_payments_to_idx on public.group_payments (to_user);
create unique index group_payments_client_ref_idx on public.group_payments (group_id, client_ref)
  where client_ref is not null;

alter table public.group_payments enable row level security;
create policy "Members read payments" on public.group_payments
  for select to authenticated using (public.is_group_member(group_id));
revoke all on public.group_payments from anon, authenticated;
grant select on public.group_payments to authenticated;

alter table public.group_payments replica identity full;
alter publication supabase_realtime add table public.group_payments;

-- Stage 06 per-share "settled" flags become payments, so balances stay identical.
insert into public.group_payments
  (group_id, from_user, to_user, amount, currency, method, note, status,
   recorded_by, responded_by, responded_at, created_at)
select s.group_id, s.user_id, e.paid_by, s.share_amount, e.currency, 'other', 'Migrated settlement',
       'confirmed', coalesce(s.settled_by, s.user_id), e.paid_by, coalesce(s.settled_at, now()),
       coalesce(s.settled_at, now())
  from public.group_expense_splits s
  join public.group_expenses e on e.id = s.expense_id
 where s.is_settled and s.user_id <> e.paid_by and s.share_amount > 0;

drop function if exists public.set_split_settled(uuid, boolean);
drop function if exists public.settle_up(uuid, uuid);

-- ---------------------------------------------------------------- Balances
create or replace function public._group_balances(p_group uuid)
returns table (
  user_id uuid, paid numeric, share numeric, sent numeric, received numeric,
  pending_out numeric, pending_in numeric, net numeric)
language sql
stable
security definer
set search_path = ''
as $$
  with people as (
    select m.user_id as u from public.group_members m where m.group_id = p_group
    union select e.paid_by from public.group_expenses e where e.group_id = p_group
    union select s.user_id from public.group_expense_splits s where s.group_id = p_group
    union select p.from_user from public.group_payments p where p.group_id = p_group
    union select p.to_user from public.group_payments p where p.group_id = p_group
  ),
  x as (
    select pe.u,
      coalesce((select sum(e.amount) from public.group_expenses e
                 where e.group_id = p_group and e.paid_by = pe.u), 0) as paid,
      coalesce((select sum(s.share_amount) from public.group_expense_splits s
                 where s.group_id = p_group and s.user_id = pe.u), 0) as share,
      coalesce((select sum(p.amount) from public.group_payments p
                 where p.group_id = p_group and p.from_user = pe.u and p.status = 'confirmed'), 0) as sent,
      coalesce((select sum(p.amount) from public.group_payments p
                 where p.group_id = p_group and p.to_user = pe.u and p.status = 'confirmed'), 0) as received,
      coalesce((select sum(p.amount) from public.group_payments p
                 where p.group_id = p_group and p.from_user = pe.u and p.status = 'pending'), 0) as pending_out,
      coalesce((select sum(p.amount) from public.group_payments p
                 where p.group_id = p_group and p.to_user = pe.u and p.status = 'pending'), 0) as pending_in
    from people pe
  )
  select u, paid, share, sent, received, pending_out, pending_in,
         paid - share + sent - received
    from x
$$;

-- Greedy min-transfer plan: repeatedly match the largest debtor with the
-- largest creditor. Produces at most (people − 1) transfers and settles every
-- balance exactly. With p_after_pending, payments awaiting confirmation are
-- treated as done so nobody is asked to pay the same debt twice.
create or replace function public._settlement_plan(p_group uuid, p_after_pending boolean default true)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  ids uuid[];
  vals numeric[];
  n int;
  i int;
  d int;
  c int;
  t numeric;
  plan jsonb := '[]'::jsonb;
  guard int := 0;
begin
  select array_agg(b.user_id order by b.user_id),
         array_agg(case when p_after_pending then b.net + b.pending_out - b.pending_in else b.net end
                   order by b.user_id)
    into ids, vals
    from public._group_balances(p_group) b;
  n := coalesce(array_length(ids, 1), 0);
  loop
    d := null; c := null;
    for i in 1..n loop
      if vals[i] < 0 and (d is null or vals[i] < vals[d]) then d := i; end if;
      if vals[i] > 0 and (c is null or vals[i] > vals[c]) then c := i; end if;
    end loop;
    exit when d is null or c is null;
    t := least(-vals[d], vals[c]);
    plan := plan || jsonb_build_array(jsonb_build_object('from', ids[d], 'to', ids[c], 'amount', t));
    vals[d] := vals[d] + t;
    vals[c] := vals[c] - t;
    guard := guard + 1;
    exit when guard > n * 2;
  end loop;
  return plan;
end;
$$;

create or replace function public._has_open_balance(p_group uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select b.net <> 0 or b.pending_out <> 0 or b.pending_in <> 0
                     from public._group_balances(p_group) b where b.user_id = p_user), false)
$$;

create or replace function public._lock_group(p_group uuid)
returns void
language sql
set search_path = ''
as $$
  select pg_advisory_xact_lock(hashtextextended('group:' || p_group::text, 0))
$$;

-- ---------------------------------------------------------------- Payments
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
begin
  perform public._require_member(p_group);
  perform public._lock_group(p_group);

  if p_client_ref is not null then
    select id into existing from public.group_payments where group_id = p_group and client_ref = p_client_ref;
    if found then return existing; end if;  -- retried request: no duplicate
  end if;

  if u <> p_from and u <> p_to then
    raise exception 'Only the payer or the receiver can record this payment' using errcode = '42501';
  end if;
  if p_from = p_to then
    raise exception 'Choose two different members' using errcode = '22023';
  end if;
  if not exists (select 1 from public.group_members where group_id = p_group and user_id = p_from)
     or not exists (select 1 from public.group_members where group_id = p_group and user_id = p_to) then
    raise exception 'Both people must be group members' using errcode = '22023';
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

  -- Server-side limit: what the payer still owes and the receiver is still
  -- owed, counting payments that are already waiting for confirmation.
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

  insert into public.group_payments
    (group_id, from_user, to_user, amount, currency, method, note, proof_path, status,
     recorded_by, responded_by, responded_at, client_ref)
  values
    (p_group, p_from, p_to, p_amount, g.currency, p_method, nullif(trim(p_note), ''), p_proof_path,
     case when u = p_to then 'confirmed' else 'pending' end,  -- the receiver's word confirms it
     u,
     case when u = p_to then u end,
     case when u = p_to then now() end,
     p_client_ref)
  returning id into pid;
  return pid;
end;
$$;

create or replace function public.confirm_payment(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  p record;
begin
  select * into p from public.group_payments where id = p_id;
  if not found then
    raise exception 'Payment not found' using errcode = '42501';
  end if;
  perform public._require_member(p.group_id);
  perform public._lock_group(p.group_id);
  select * into p from public.group_payments where id = p_id for update;
  if u <> p.to_user then
    raise exception 'Only the receiver can confirm this payment' using errcode = '42501';
  end if;
  if p.status <> 'pending' then
    raise exception 'This payment is no longer pending' using errcode = '22023';
  end if;
  update public.group_payments
     set status = 'confirmed', responded_by = u, responded_at = now()
   where id = p_id;
end;
$$;

create or replace function public.reject_payment(p_id uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  p record;
begin
  select * into p from public.group_payments where id = p_id;
  if not found then
    raise exception 'Payment not found' using errcode = '42501';
  end if;
  perform public._require_member(p.group_id);
  perform public._lock_group(p.group_id);
  select * into p from public.group_payments where id = p_id for update;
  if u <> p.to_user then
    raise exception 'Only the receiver can reject this payment' using errcode = '42501';
  end if;
  if p.status <> 'pending' then
    raise exception 'This payment is no longer pending' using errcode = '22023';
  end if;
  if nullif(trim(p_reason), '') is null then
    raise exception 'Give a reason for rejecting' using errcode = '22023';
  end if;
  update public.group_payments
     set status = 'rejected', responded_by = u, responded_at = now(), response_note = trim(p_reason)
   where id = p_id;
end;
$$;

create or replace function public.cancel_payment(p_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  p record;
begin
  select * into p from public.group_payments where id = p_id;
  if not found then
    raise exception 'Payment not found' using errcode = '42501';
  end if;
  perform public._require_member(p.group_id);
  perform public._lock_group(p.group_id);
  select * into p from public.group_payments where id = p_id for update;
  if u <> p.recorded_by then
    raise exception 'Only the person who recorded this payment can cancel it' using errcode = '42501';
  end if;
  if p.status <> 'pending' then
    raise exception 'This payment is no longer pending' using errcode = '22023';
  end if;
  update public.group_payments
     set status = 'cancelled', responded_by = u, responded_at = now()
   where id = p_id;
  return p.proof_path;
end;
$$;

-- ---------------------------------------------------------------- Read models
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

create or replace function public.my_groups()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with me as (select public._uid() as u)
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', g.id, 'name', g.name, 'type', g.type, 'currency', g.currency,
           'image_path', g.image_path, 'description', g.description,
           'member_count', (select count(*) from public.group_members x where x.group_id = g.id),
           'total_expenses', coalesce((select sum(amount) from public.group_expenses x where x.group_id = g.id), 0),
           'my_net', coalesce((select b.net from public._group_balances(g.id) b where b.user_id = (select u from me)), 0),
           'pending_for_me', (select count(*) from public.group_payments p
                               where p.group_id = g.id and p.status = 'pending' and p.to_user = (select u from me)),
           'last_activity', greatest(g.updated_at, (select max(created_at) from public.group_expenses x where x.group_id = g.id)))
         order by greatest(g.updated_at, (select max(created_at) from public.group_expenses x where x.group_id = g.id)) desc), '[]'::jsonb)
    from public.groups g
    join public.group_members m on m.group_id = g.id and m.user_id = (select u from me)
$$;

create or replace function public.my_group_activity(p_limit int default 40)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(x order by x.occurred_on desc, x.created_at desc), '[]'::jsonb)
    from (
      select e.id, e.group_id, g.name as group_name, e.description, e.amount, e.currency,
             e.paid_by, e.occurred_on, e.created_at, c.icon as category_icon,
             (select display_name from public.group_members m where m.group_id = e.group_id and m.user_id = e.paid_by) as paid_by_name,
             (select share_amount from public.group_expense_splits s where s.expense_id = e.id and s.user_id = auth.uid()) as my_share
        from public.group_expenses e
        join public.groups g on g.id = e.group_id
        left join public.transaction_categories c on c.id = e.category_id
       where e.group_id in (select group_id from public.group_members where user_id = public._uid())
       order by e.occurred_on desc, e.created_at desc
       limit least(greatest(p_limit, 1), 100)
    ) x
$$;

-- ---------------------------------------------------------------- Grants
revoke execute on function public._group_balances(uuid) from public, anon, authenticated;
revoke execute on function public._settlement_plan(uuid, boolean) from public, anon, authenticated;
revoke execute on function public._has_open_balance(uuid, uuid) from public, anon, authenticated;
revoke execute on function public._lock_group(uuid) from public, anon, authenticated;
do $$
declare f text;
begin
  foreach f in array array[
    'public.record_payment(uuid, uuid, uuid, numeric, text, text, text, uuid)',
    'public.confirm_payment(uuid)',
    'public.reject_payment(uuid, text)',
    'public.cancel_payment(uuid)',
    'public.group_overview(uuid)',
    'public.my_groups()',
    'public.my_group_activity(int)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
