-- Stage 06 (2/2) — Shared expenses: RPCs (all writes go through these)

create or replace function public._uid()
returns uuid
language plpgsql
stable
set search_path = ''
as $$
declare u uuid := auth.uid();
begin
  if u is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;
  return u;
end;
$$;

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
    'Member')
$$;

create or replace function public._require_member(p_group uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare r text;
begin
  select role into r from public.group_members where group_id = p_group and user_id = public._uid();
  if r is null then
    raise exception 'Group not found' using errcode = '42501';
  end if;
  return r;
end;
$$;

create or replace function public._has_open_balance(p_group uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.group_expense_splits s
      join public.group_expenses e on e.id = s.expense_id
     where s.group_id = p_group and not s.is_settled
       and ((s.user_id = p_user and e.paid_by <> p_user)
         or (e.paid_by = p_user and s.user_id <> p_user))
  )
$$;

create or replace function public._log_expense(p_group uuid, p_expense uuid, p_action text, p_detail jsonb)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.group_expense_history (group_id, expense_id, action, actor, actor_name, detail)
  values (p_group, p_expense, p_action, auth.uid(), public._display_name(auth.uid()), coalesce(p_detail, '{}'::jsonb))
$$;

-- ---------------------------------------------------------------- Groups
create or replace function public.create_group(p_name text, p_description text, p_type text, p_currency text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  g uuid;
begin
  insert into public.groups (name, description, type, currency, created_by)
  values (trim(p_name), nullif(trim(p_description), ''), p_type, upper(p_currency), u)
  returning id into g;
  insert into public.group_members (group_id, user_id, role, display_name, avatar_url)
  values (g, u, 'owner', public._display_name(u),
          (select avatar_url from public.profiles where id = u));
  return g;
end;
$$;

create or replace function public.update_group(
  p_group uuid, p_name text, p_description text, p_type text, p_currency text,
  p_image_path text, p_clear_image boolean default false)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare cur text;
begin
  if public._require_member(p_group) <> 'owner' then
    raise exception 'Only the group owner can edit the group' using errcode = '42501';
  end if;
  select currency into cur from public.groups where id = p_group;
  if upper(p_currency) <> cur and exists (select 1 from public.group_expenses where group_id = p_group) then
    raise exception 'Group currency cannot change once it has expenses' using errcode = '23514';
  end if;
  if p_image_path is not null and split_part(p_image_path, '/', 1) <> p_group::text then
    raise exception 'Invalid image' using errcode = '23514';
  end if;
  update public.groups
     set name = trim(p_name),
         description = nullif(trim(p_description), ''),
         type = p_type,
         currency = upper(p_currency),
         image_path = case when p_clear_image then null else coalesce(p_image_path, image_path) end,
         updated_at = now()
   where id = p_group;
end;
$$;

create or replace function public.delete_group(p_group uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public._require_member(p_group) <> 'owner' then
    raise exception 'Only the group owner can delete the group' using errcode = '42501';
  end if;
  delete from public.groups where id = p_group;
end;
$$;

-- ---------------------------------------------------------------- Invitations
create or replace function public.create_invitation(p_group uuid, p_email text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  em text := lower(nullif(trim(p_email), ''));
  inv record;
begin
  perform public._require_member(p_group);
  if em is not null then
    if exists (select 1 from public.group_members m join auth.users au on au.id = m.user_id
                where m.group_id = p_group and lower(au.email) = em) then
      raise exception 'Already a member' using errcode = '23505';
    end if;
    select * into inv from public.group_invitations
     where group_id = p_group and lower(email) = em and expires_at > now()
     limit 1;
    if found then
      return jsonb_build_object('id', inv.id, 'token', inv.token, 'email', inv.email);
    end if;
  end if;
  insert into public.group_invitations (group_id, email, invited_by)
  values (p_group, em, u)
  returning * into inv;
  return jsonb_build_object('id', inv.id, 'token', inv.token, 'email', inv.email);
end;
$$;

create or replace function public.revoke_invitation(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare g uuid;
begin
  select group_id into g from public.group_invitations where id = p_id;
  if g is null then return; end if;
  perform public._require_member(g);
  delete from public.group_invitations where id = p_id;
end;
$$;

-- Callable before sign-in so the join page can show what you are joining.
create or replace function public.preview_invitation(p_token text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  inv record;
  g record;
begin
  select * into inv from public.group_invitations where token = p_token;
  if not found or inv.expires_at < now() then
    return jsonb_build_object('valid', false);
  end if;
  select * into g from public.groups where id = inv.group_id;
  return jsonb_build_object(
    'valid', true,
    'group_id', g.id,
    'name', g.name,
    'type', g.type,
    'currency', g.currency,
    'member_count', (select count(*) from public.group_members where group_id = g.id),
    'invited_by', public._display_name(inv.invited_by),
    'email', inv.email,
    'already_member', auth.uid() is not null and exists (
      select 1 from public.group_members where group_id = g.id and user_id = auth.uid())
  );
end;
$$;

create or replace function public._join(p_group uuid, p_user uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.group_members (group_id, user_id, role, display_name, avatar_url)
  values (p_group, p_user, 'member', public._display_name(p_user),
          (select avatar_url from public.profiles where id = p_user))
  on conflict (group_id, user_id) do nothing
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
  my_email text;
begin
  select * into inv from public.group_invitations where token = p_token;
  if not found or inv.expires_at < now() then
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
    delete from public.group_invitations where id = inv.id;  -- single-use
  end if;
  return inv.group_id;
end;
$$;

create or replace function public.my_invitations()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', i.id, 'token', i.token, 'group_id', g.id, 'name', g.name, 'type', g.type,
           'currency', g.currency, 'invited_by', public._display_name(i.invited_by),
           'created_at', i.created_at) order by i.created_at desc), '[]'::jsonb)
    from public.group_invitations i
    join public.groups g on g.id = i.group_id
   where i.email is not null and i.expires_at > now()
     and lower(i.email) = (select lower(email) from auth.users where id = auth.uid())
     and not exists (select 1 from public.group_members m where m.group_id = i.group_id and m.user_id = auth.uid())
$$;

create or replace function public.decline_invitation(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.group_invitations i
   where i.id = p_id
     and lower(i.email) = (select lower(email) from auth.users where id = public._uid());
end;
$$;

-- ---------------------------------------------------------------- Membership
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
  if r = 'owner' then
    select user_id into heir from public.group_members where group_id = p_group order by joined_at limit 1;
    if heir is null then
      delete from public.groups where id = p_group;  -- last member left
    else
      update public.group_members set role = 'owner' where group_id = p_group and user_id = heir;
    end if;
  end if;
end;
$$;

create or replace function public.remove_member(p_group uuid, p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public._require_member(p_group) <> 'owner' then
    raise exception 'Only the group owner can remove members' using errcode = '42501';
  end if;
  if p_user = auth.uid() then
    raise exception 'Use leave group instead' using errcode = '22023';
  end if;
  if public._has_open_balance(p_group, p_user) then
    raise exception 'This member still has unsettled balances' using errcode = '23514';
  end if;
  delete from public.group_members where group_id = p_group and user_id = p_user;
end;
$$;

-- ---------------------------------------------------------------- Expenses
-- p_splits: [{"user_id": uuid, "value": number}]
--   equal      → ignored (all current members, equal parts)
--   selected   → chosen members, equal parts (value ignored)
--   exact      → value = amount owed (must add up to the total)
--   percentage → value = percent (must add up to 100)
--   shares     → value = weight (> 0)
-- Rounding remainders go to the largest fractional parts, so shares always
-- add up exactly to the total in the group's currency precision.
create or replace function public.save_group_expense(
  p_group uuid, p_expense uuid, p_description text, p_amount numeric, p_paid_by uuid,
  p_date date, p_category uuid, p_method text, p_notes text, p_receipt_path text,
  p_splits jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  r text := public._require_member(p_group);
  g record;
  dec int;
  unit numeric;
  exp_id uuid := p_expense;
  old record;
  total numeric;
  bad uuid;
  cnt int;
begin
  select * into g from public.groups where id = p_group;
  dec := public.currency_decimals(g.currency);
  unit := power(10::numeric, -dec);

  if p_method not in ('equal', 'exact', 'percentage', 'shares', 'selected') then
    raise exception 'Unknown split method' using errcode = '22023';
  end if;
  if p_amount is null or p_amount <= 0 or round(p_amount, dec) <> p_amount then
    raise exception 'Invalid amount' using errcode = '22023';
  end if;
  if not exists (select 1 from public.group_members where group_id = p_group and user_id = p_paid_by) then
    raise exception 'Payer must be a group member' using errcode = '22023';
  end if;
  if p_category is not null and not exists (
       select 1 from public.transaction_categories c
        where c.id = p_category and c.kind = 'expense' and (c.user_id is null or c.user_id = u)) then
    raise exception 'Category not found' using errcode = '23503';
  end if;
  if p_receipt_path is not null and split_part(p_receipt_path, '/', 1) <> p_group::text then
    raise exception 'Invalid receipt' using errcode = '23514';
  end if;

  if exp_id is not null then
    select * into old from public.group_expenses where id = exp_id and group_id = p_group;
    if not found then
      raise exception 'Expense not found' using errcode = '42501';
    end if;
    if u <> old.created_by and u <> old.paid_by and r <> 'owner' then
      raise exception 'Only the creator, payer or group owner can edit this expense' using errcode = '42501';
    end if;
  end if;

  -- Participants with weights.
  create temp table if not exists _p (user_id uuid primary key, w numeric not null, ord int) on commit drop;
  delete from pg_temp._p;
  if p_method = 'equal' then
    insert into pg_temp._p select user_id, 1, row_number() over (order by joined_at)
      from public.group_members where group_id = p_group;
  else
    insert into pg_temp._p
    select (e->>'user_id')::uuid,
           case when p_method = 'selected' then 1 else coalesce((e->>'value')::numeric, 0) end,
           ord
      from jsonb_array_elements(coalesce(p_splits, '[]'::jsonb)) with ordinality as x(e, ord);
  end if;

  select count(*) into cnt from pg_temp._p;
  if cnt = 0 then
    raise exception 'Choose at least one participant' using errcode = '22023';
  end if;
  select p.user_id into bad from pg_temp._p p
   where not exists (select 1 from public.group_members m where m.group_id = p_group and m.user_id = p.user_id)
   limit 1;
  if bad is not null then
    raise exception 'Every participant must be a group member' using errcode = '22023';
  end if;
  if exists (select 1 from pg_temp._p where w < 0) then
    raise exception 'Split values cannot be negative' using errcode = '22023';
  end if;

  select sum(w) into total from pg_temp._p;
  if p_method = 'exact' then
    if exists (select 1 from pg_temp._p where round(w, dec) <> w) or total <> p_amount then
      raise exception 'Exact amounts must add up to the total' using errcode = '22023';
    end if;
  elsif p_method = 'percentage' then
    if abs(total - 100) > 0.0001 then
      raise exception 'Percentages must add up to 100%%' using errcode = '22023';
    end if;
  elsif total <= 0 then
    raise exception 'Shares must be greater than zero' using errcode = '22023';
  end if;

  if exp_id is null then
    insert into public.group_expenses
      (group_id, description, amount, currency, paid_by, occurred_on, category_id,
       split_method, notes, receipt_path, created_by)
    values
      (p_group, trim(p_description), p_amount, g.currency, p_paid_by, coalesce(p_date, current_date),
       p_category, p_method, nullif(trim(p_notes), ''), p_receipt_path, u)
    returning id into exp_id;
  else
    update public.group_expenses
       set description = trim(p_description), amount = p_amount, paid_by = p_paid_by,
           occurred_on = coalesce(p_date, current_date), category_id = p_category,
           split_method = p_method, notes = nullif(trim(p_notes), ''),
           receipt_path = p_receipt_path, updated_at = now()
     where id = exp_id;
    delete from public.group_expense_splits where expense_id = exp_id;
  end if;

  insert into public.group_expense_splits
    (expense_id, group_id, user_id, share_amount, input_value, is_settled, settled_at, settled_by)
  select exp_id, p_group, s.user_id, s.share,
         case when p_method in ('exact', 'percentage', 'shares') then s.w end,
         s.user_id = p_paid_by,
         case when s.user_id = p_paid_by then now() end,
         case when s.user_id = p_paid_by then p_paid_by end
    from (
      select x.user_id, x.w,
             case when p_method = 'exact' then x.w
                  else x.fl + case when x.rn <= k.n then unit else 0 end end as share
        from (
          select p.user_id, p.w, p.ord,
                 trunc(p_amount * p.w / total, dec) as fl,
                 row_number() over (order by (p_amount * p.w / total) - trunc(p_amount * p.w / total, dec) desc, p.ord) as rn
            from pg_temp._p p
        ) x,
        (select round((p_amount - sum(trunc(p_amount * w / total, dec))) / unit)::int as n from pg_temp._p) k
    ) s;

  perform public._log_expense(p_group, exp_id,
    case when p_expense is null then 'created' else 'updated' end,
    jsonb_build_object('description', trim(p_description), 'amount', p_amount,
                       'currency', g.currency, 'method', p_method,
                       'paid_by', public._display_name(p_paid_by)));
  return exp_id;
end;
$$;

create or replace function public.delete_group_expense(p_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  e record;
  r text;
begin
  select * into e from public.group_expenses where id = p_id;
  if not found then
    raise exception 'Expense not found' using errcode = '42501';
  end if;
  r := public._require_member(e.group_id);
  if auth.uid() <> e.created_by and auth.uid() <> e.paid_by and r <> 'owner' then
    raise exception 'Only the creator, payer or group owner can delete this expense' using errcode = '42501';
  end if;
  perform public._log_expense(e.group_id, e.id, 'deleted',
    jsonb_build_object('description', e.description, 'amount', e.amount, 'currency', e.currency));
  delete from public.group_expenses where id = p_id;
  return e.receipt_path;
end;
$$;

-- Debtor or payer can mark one share paid / unpaid.
create or replace function public.set_split_settled(p_split uuid, p_settled boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  s record;
begin
  select sp.*, e.paid_by, e.description, e.currency into s
    from public.group_expense_splits sp join public.group_expenses e on e.id = sp.expense_id
   where sp.id = p_split;
  if not found then
    raise exception 'Share not found' using errcode = '42501';
  end if;
  perform public._require_member(s.group_id);
  if u <> s.user_id and u <> s.paid_by then
    raise exception 'Only the payer or this member can change the payment status' using errcode = '42501';
  end if;
  if s.user_id = s.paid_by then
    return;  -- payer's own share is always settled
  end if;
  update public.group_expense_splits
     set is_settled = p_settled,
         settled_at = case when p_settled then now() end,
         settled_by = case when p_settled then u end
   where id = p_split;
  perform public._log_expense(s.group_id, s.expense_id,
    case when p_settled then 'settled' else 'unsettled' end,
    jsonb_build_object('member', public._display_name(s.user_id), 'amount', s.share_amount, 'currency', s.currency));
end;
$$;

-- Settle everything between me and another member (both directions).
create or replace function public.settle_up(p_group uuid, p_other uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid := public._uid();
  n int := 0;
  rec record;
begin
  perform public._require_member(p_group);
  for rec in
    select sp.id, sp.expense_id, sp.user_id, sp.share_amount, e.currency
      from public.group_expense_splits sp join public.group_expenses e on e.id = sp.expense_id
     where sp.group_id = p_group and not sp.is_settled
       and ((sp.user_id = u and e.paid_by = p_other) or (sp.user_id = p_other and e.paid_by = u))
  loop
    update public.group_expense_splits
       set is_settled = true, settled_at = now(), settled_by = u
     where id = rec.id;
    n := n + 1;
    perform public._log_expense(p_group, rec.expense_id, 'settled',
      jsonb_build_object('member', public._display_name(rec.user_id), 'amount', rec.share_amount,
                         'currency', rec.currency, 'settle_up', true));
  end loop;
  return n;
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
  result jsonb;
begin
  select * into g from public.groups where id = p_group;

  with open_splits as (
    select sp.user_id as debtor, e.paid_by as creditor, sp.share_amount as amt
      from public.group_expense_splits sp join public.group_expenses e on e.id = sp.expense_id
     where sp.group_id = p_group and not sp.is_settled and sp.user_id <> e.paid_by
  ),
  pairs as (
    select least(debtor, creditor) as a, greatest(debtor, creditor) as b,
           sum(case when debtor = least(debtor, creditor) then amt else -amt end) as a_owes_b
      from open_splits group by 1, 2
  )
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
               'user_id', m.user_id, 'name', m.display_name, 'avatar_url', m.avatar_url,
               'role', m.role, 'joined_at', m.joined_at,
               'net', coalesce((select sum(amt) from open_splits where creditor = m.user_id), 0)
                    - coalesce((select sum(amt) from open_splits where debtor = m.user_id), 0))
             order by m.joined_at)
        from public.group_members m where m.group_id = p_group), '[]'::jsonb),
    'debts', coalesce((
      select jsonb_agg(jsonb_build_object(
               'from', case when a_owes_b > 0 then a else b end,
               'to', case when a_owes_b > 0 then b else a end,
               'amount', abs(a_owes_b)) order by abs(a_owes_b) desc)
        from pairs where a_owes_b <> 0), '[]'::jsonb),
    'recent', coalesce((
      select jsonb_agg(x order by x.occurred_on desc, x.created_at desc)
        from (
          select e.id, e.description, e.amount, e.currency, e.paid_by, e.occurred_on, e.created_at,
                 e.split_method, e.receipt_path is not null as has_receipt,
                 c.slug as category_slug, c.name as category_name, c.icon as category_icon,
                 (select share_amount from public.group_expense_splits s where s.expense_id = e.id and s.user_id = u) as my_share,
                 (select is_settled from public.group_expense_splits s where s.expense_id = e.id and s.user_id = u) as my_settled,
                 (select count(*) from public.group_expense_splits s where s.expense_id = e.id and not s.is_settled) as open_count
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

create or replace function public.group_expense_detail(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  e record;
  r text;
begin
  select * into e from public.group_expenses where id = p_id;
  if not found then
    raise exception 'Expense not found' using errcode = '42501';
  end if;
  r := public._require_member(e.group_id);
  return jsonb_build_object(
    'expense', (select to_jsonb(x) from (
        select ge.*, c.slug as category_slug, c.name as category_name, c.icon as category_icon,
               coalesce((select display_name from public.group_members m where m.group_id = ge.group_id and m.user_id = ge.paid_by),
                        public._display_name(ge.paid_by)) as paid_by_name,
               coalesce((select display_name from public.group_members m where m.group_id = ge.group_id and m.user_id = ge.created_by),
                        public._display_name(ge.created_by)) as created_by_name
          from public.group_expenses ge
          left join public.transaction_categories c on c.id = ge.category_id
         where ge.id = p_id) x),
    'me', auth.uid(),
    'my_role', r,
    'splits', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', s.id, 'user_id', s.user_id,
               'name', coalesce(m.display_name, public._display_name(s.user_id)),
               'share', s.share_amount, 'input', s.input_value, 'settled', s.is_settled,
               'settled_at', s.settled_at) order by s.share_amount desc)
        from public.group_expense_splits s
        left join public.group_members m on m.group_id = s.group_id and m.user_id = s.user_id
       where s.expense_id = p_id), '[]'::jsonb),
    'history', coalesce((
      select jsonb_agg(jsonb_build_object('action', h.action, 'actor', h.actor_name,
                                          'detail', h.detail, 'at', h.created_at) order by h.created_at)
        from public.group_expense_history h where h.expense_id = p_id), '[]'::jsonb)
  );
end;
$$;

create or replace function public.my_groups()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with me as (select public._uid() as u),
  open_splits as (
    select sp.group_id, sp.user_id as debtor, e.paid_by as creditor, sp.share_amount as amt
      from public.group_expense_splits sp join public.group_expenses e on e.id = sp.expense_id
     where not sp.is_settled and sp.user_id <> e.paid_by
       and sp.group_id in (select group_id from public.group_members where user_id = (select u from me))
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', g.id, 'name', g.name, 'type', g.type, 'currency', g.currency,
           'image_path', g.image_path, 'description', g.description,
           'member_count', (select count(*) from public.group_members x where x.group_id = g.id),
           'total_expenses', coalesce((select sum(amount) from public.group_expenses x where x.group_id = g.id), 0),
           'my_net', coalesce((select sum(amt) from open_splits o where o.group_id = g.id and o.creditor = (select u from me)), 0)
                   - coalesce((select sum(amt) from open_splits o where o.group_id = g.id and o.debtor = (select u from me)), 0),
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
             (select share_amount from public.group_expense_splits s where s.expense_id = e.id and s.user_id = auth.uid()) as my_share,
             (select is_settled from public.group_expense_splits s where s.expense_id = e.id and s.user_id = auth.uid()) as my_settled
        from public.group_expenses e
        join public.groups g on g.id = e.group_id
        left join public.transaction_categories c on c.id = e.category_id
       where e.group_id in (select group_id from public.group_members where user_id = public._uid())
       order by e.occurred_on desc, e.created_at desc
       limit least(greatest(p_limit, 1), 100)
    ) x
$$;

-- ---------------------------------------------------------------- Grants
do $$
declare f text;
begin
  foreach f in array array[
    'public._uid()', 'public._display_name(uuid)', 'public._require_member(uuid)',
    'public._has_open_balance(uuid, uuid)', 'public._log_expense(uuid, uuid, text, jsonb)',
    'public._join(uuid, uuid)'] loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
  foreach f in array array[
    'public.create_group(text, text, text, text)',
    'public.update_group(uuid, text, text, text, text, text, boolean)',
    'public.delete_group(uuid)',
    'public.create_invitation(uuid, text)',
    'public.revoke_invitation(uuid)',
    'public.accept_invitation(text)',
    'public.my_invitations()',
    'public.decline_invitation(uuid)',
    'public.leave_group(uuid)',
    'public.remove_member(uuid, uuid)',
    'public.save_group_expense(uuid, uuid, text, numeric, uuid, date, uuid, text, text, text, jsonb)',
    'public.delete_group_expense(uuid)',
    'public.set_split_settled(uuid, boolean)',
    'public.settle_up(uuid, uuid)',
    'public.group_overview(uuid)',
    'public.group_expense_detail(uuid)',
    'public.my_groups()',
    'public.my_group_activity(int)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

revoke execute on function public.preview_invitation(text) from public;
grant execute on function public.preview_invitation(text) to anon, authenticated;
