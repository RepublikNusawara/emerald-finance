-- Stage 08 — Personal debts & lending
--
-- debts: one record per loan (I owe / owed to me). debt_payments: installments.
-- Outstanding = amount − sum(payments), never below zero (enforced).
-- Optional account_id on a debt or a payment moves money in that account
-- WITHOUT counting as income or expense. Personal debts never touch group
-- settlement balances (separate tables), so nothing is counted twice.

-- ---------------------------------------------------------------- debts: new fields
alter table public.debts drop constraint if exists debts_note_check;
alter table public.debts drop constraint if exists debts_counterparty_check;
alter table public.debts
  add column contact            text check (char_length(contact) <= 120),
  add column description        text check (char_length(description) <= 140),
  add column borrowed_on        date not null default current_date,
  add column attachment_path    text,
  add column account_id         uuid references public.accounts (id) on delete set null,
  add column remind_days_before int default 3 check (remind_days_before between 0 and 60),
  add column client_ref         uuid,
  add column updated_at         timestamptz not null default now(),
  add constraint debts_counterparty_check check (char_length(trim(counterparty)) between 1 and 80),
  add constraint debts_note_check check (char_length(note) <= 1000),
  add constraint debts_due_after_start check (due_date is null or due_date >= borrowed_on);
create unique index debts_client_ref_idx on public.debts (user_id, client_ref) where client_ref is not null;
create index debts_account_idx on public.debts (account_id);

-- ---------------------------------------------------------------- payments
create table public.debt_payments (
  id          uuid primary key default gen_random_uuid(),
  debt_id     uuid not null references public.debts (id) on delete cascade,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  amount      numeric(18,2) not null check (amount > 0),
  paid_on     date not null default current_date,
  account_id  uuid references public.accounts (id) on delete set null,
  note        text check (char_length(note) <= 300),
  client_ref  uuid,
  created_at  timestamptz not null default now()
);
create index debt_payments_debt_idx on public.debt_payments (debt_id, paid_on);
create index debt_payments_account_idx on public.debt_payments (account_id);
create unique index debt_payments_client_ref_idx on public.debt_payments (user_id, client_ref)
  where client_ref is not null;

alter table public.debt_payments enable row level security;
create policy "Own rows: select" on public.debt_payments for select to authenticated using (user_id = auth.uid());
create policy "Own rows: insert" on public.debt_payments for insert to authenticated with check (user_id = auth.uid());
create policy "Own rows: update" on public.debt_payments for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "Own rows: delete" on public.debt_payments for delete to authenticated using (user_id = auth.uid());
revoke all on public.debt_payments from anon;
grant select, insert, update, delete on public.debt_payments to authenticated;

-- ---------------------------------------------------------------- validation
create or replace function public._check_debt_account(p_account uuid, p_user uuid, p_currency text)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
declare a record;
begin
  if p_account is null then return; end if;
  select * into a from public.accounts where id = p_account;
  if not found or a.user_id <> p_user then
    raise exception 'Account not found' using errcode = '23503';
  end if;
  if a.is_archived then
    raise exception 'Account is archived' using errcode = '23514';
  end if;
  if a.currency <> p_currency then
    raise exception 'Account currency must match the debt currency' using errcode = '23514';
  end if;
end;
$$;

create or replace function public.validate_debt()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare paid numeric;
begin
  new.counterparty := trim(new.counterparty);
  new.currency := upper(new.currency);
  if round(new.amount, public.currency_decimals(new.currency)) <> new.amount then
    raise exception 'Invalid amount' using errcode = '22023';
  end if;
  if new.attachment_path is not null and split_part(new.attachment_path, '/', 1) <> new.user_id::text then
    raise exception 'Invalid attachment' using errcode = '23514';
  end if;
  if tg_op = 'INSERT' then
    perform public._check_debt_account(new.account_id, new.user_id, new.currency);
  elsif new.account_id is distinct from old.account_id or new.currency <> old.currency then
    perform public._check_debt_account(new.account_id, new.user_id, new.currency);
  end if;
  if tg_op = 'UPDATE' then
    if new.user_id <> old.user_id or new.direction <> old.direction then
      raise exception 'Direction cannot change; create a new record' using errcode = '23514';
    end if;
    select coalesce(sum(amount), 0) into paid from public.debt_payments where debt_id = new.id;
    if paid > 0 and new.currency <> old.currency then
      raise exception 'Currency cannot change once payments exist' using errcode = '23514';
    end if;
    if new.amount < paid then
      raise exception 'Amount cannot be less than what was already paid' using errcode = '23514';
    end if;
    new.is_settled := paid >= new.amount;
    new.updated_at := now();
  else
    new.is_settled := false;
  end if;
  return new;
end;
$$;

create trigger debts_validate before insert or update on public.debts
  for each row execute function public.validate_debt();

create or replace function public.validate_debt_payment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  d record;
  paid numeric;
begin
  -- Lock the debt so concurrent installments cannot over-pay it.
  select * into d from public.debts where id = new.debt_id for update;
  if not found or d.user_id <> new.user_id then
    raise exception 'Debt not found' using errcode = '23503';
  end if;
  if tg_op = 'UPDATE' then
    if new.debt_id <> old.debt_id then
      raise exception 'A payment cannot move to another debt' using errcode = '23514';
    end if;
  end if;
  if round(new.amount, public.currency_decimals(d.currency)) <> new.amount then
    raise exception 'Invalid amount' using errcode = '22023';
  end if;
  if tg_op = 'INSERT' then
    perform public._check_debt_account(new.account_id, new.user_id, d.currency);
    select coalesce(sum(amount), 0) into paid from public.debt_payments where debt_id = new.debt_id;
  else
    if new.account_id is distinct from old.account_id then
      perform public._check_debt_account(new.account_id, new.user_id, d.currency);
    end if;
    select coalesce(sum(amount), 0) into paid from public.debt_payments where debt_id = new.debt_id and id <> new.id;
  end if;
  if paid + new.amount > d.amount then
    raise exception 'Payment exceeds the outstanding balance (max %)', d.amount - paid using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger debt_payments_validate before insert or update on public.debt_payments
  for each row execute function public.validate_debt_payment();

create or replace function public.sync_debt_settled()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare did uuid := coalesce(new.debt_id, old.debt_id);
begin
  update public.debts d
     set is_settled = (select coalesce(sum(p.amount), 0) from public.debt_payments p where p.debt_id = did) >= d.amount
   where d.id = did;
  return null;
end;
$$;

create trigger debt_payments_sync after insert or update or delete on public.debt_payments
  for each row execute function public.sync_debt_settled();

revoke execute on function public._check_debt_account(uuid, uuid, text) from public, anon, authenticated;
revoke execute on function public.validate_debt() from public, anon, authenticated;
revoke execute on function public.validate_debt_payment() from public, anon, authenticated;
revoke execute on function public.sync_debt_settled() from public, anon, authenticated;

-- ---------------------------------------------------------------- balances & status
create view public.debt_balances
with (security_invoker = true) as
select d.*,
       coalesce(p.paid, 0) as paid,
       d.amount - coalesce(p.paid, 0) as outstanding,
       p.payment_count,
       p.last_paid_on,
       case
         when coalesce(p.paid, 0) >= d.amount then 'paid'
         when d.due_date is not null and d.due_date < current_date then 'overdue'
         when coalesce(p.paid, 0) > 0 then 'partial'
         else 'pending'
       end as status,
       (d.remind_days_before is not null and d.due_date is not null
        and coalesce(p.paid, 0) < d.amount
        and current_date >= d.due_date - d.remind_days_before) as reminder_due
  from public.debts d
  left join lateral (
    select sum(x.amount) as paid, count(*)::int as payment_count, max(x.paid_on) as last_paid_on
      from public.debt_payments x where x.debt_id = d.id
  ) p on true;

grant select on public.debt_balances to authenticated;
revoke all on public.debt_balances from anon;

-- Money moved in accounts by debts (lend/borrow + repayments). Signed from
-- the account's point of view. Not income, not expense.
create view public.debt_movements
with (security_invoker = true) as
select d.id as debt_id, null::uuid as payment_id, d.user_id, d.account_id, d.borrowed_on as occurred_on,
       d.counterparty, d.direction, d.currency,
       case when d.direction = 'owed_to_me' then -d.amount else d.amount end as amount,
       case when d.direction = 'owed_to_me' then 'lent' else 'borrowed' end as kind,
       d.created_at
  from public.debts d
 where d.account_id is not null
union all
select d.id, p.id, p.user_id, p.account_id, p.paid_on,
       d.counterparty, d.direction, d.currency,
       case when d.direction = 'owed_to_me' then p.amount else -p.amount end,
       case when d.direction = 'owed_to_me' then 'repaid_to_me' else 'i_repaid' end,
       p.created_at
  from public.debt_payments p
  join public.debts d on d.id = p.debt_id
 where p.account_id is not null;

grant select on public.debt_movements to authenticated;
revoke all on public.debt_movements from anon;

create or replace view public.account_balances
with (security_invoker = true) as
select
  a.id as account_id,
  a.user_id,
  a.currency,
  a.opening_balance
    + coalesce((select sum(case t.type when 'income' then t.amount else -t.amount end)
                from public.transactions t where t.account_id = a.id), 0)
    + coalesce((select sum(t.transfer_amount)
                from public.transactions t where t.transfer_account_id = a.id), 0)
    + coalesce((select sum(m.amount) from public.debt_movements m where m.account_id = a.id), 0)
    as balance
from public.accounts a;

-- ---------------------------------------------------------------- overview RPC
create or replace function public.debts_overview()
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;
  return jsonb_build_object(
    -- Totals per currency, never mixed.
    'totals', coalesce((
      select jsonb_agg(jsonb_build_object(
               'currency', currency,
               'owed_to_me', owed_to_me,
               'i_owe', i_owe,
               'overdue_owed_to_me', overdue_in,
               'overdue_i_owe', overdue_out,
               'open_count', open_count) order by currency)
        from (select currency,
                     sum(outstanding) filter (where direction = 'owed_to_me') as owed_to_me,
                     sum(outstanding) filter (where direction = 'i_owe') as i_owe,
                     sum(outstanding) filter (where direction = 'owed_to_me' and status = 'overdue') as overdue_in,
                     sum(outstanding) filter (where direction = 'i_owe' and status = 'overdue') as overdue_out,
                     count(*) filter (where outstanding > 0) as open_count
                from public.debt_balances
               where user_id = uid
               group by currency
              having sum(outstanding) > 0) t), '[]'::jsonb),
    'open_count', (select count(*) from public.debt_balances where user_id = uid and outstanding > 0),
    'overdue_count', (select count(*) from public.debt_balances where user_id = uid and status = 'overdue'),
    'reminder_count', (select count(*) from public.debt_balances where user_id = uid and reminder_due)
  );
end;
$$;
revoke execute on function public.debts_overview() from public, anon;
grant execute on function public.debts_overview() to authenticated;

-- ---------------------------------------------------------------- realtime
alter table public.debt_payments replica identity full;
alter publication supabase_realtime add table public.debt_payments;

-- ---------------------------------------------------------------- dashboard
create or replace function public.dashboard(p_currency text, p_from date, p_to date)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  month_start date := date_trunc('month', current_date)::date;
  month_end date := (date_trunc('month', current_date) + interval '1 month - 1 day')::date;
  anchor date := least(p_to, current_date);
  week_start date := anchor - ((extract(isodow from anchor)::int) - 1);
  overall_budget numeric;
  budget_limit numeric;
  budget_spent numeric;
  result jsonb;
begin
  if uid is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;

  -- Budget for the current month in this currency.
  select amount into overall_budget from public.budgets
   where user_id = uid and currency = p_currency and category_id is null;
  if overall_budget is not null then
    budget_limit := overall_budget;
    select coalesce(sum(amount), 0) into budget_spent from public.transactions
     where user_id = uid and type = 'expense' and currency = p_currency and group_id is null
       and occurred_on between month_start and month_end;
  else
    select sum(amount) into budget_limit from public.budgets
     where user_id = uid and currency = p_currency and category_id is not null;
    select coalesce(sum(t.amount), 0) into budget_spent from public.transactions t
     where t.user_id = uid and t.type = 'expense' and t.currency = p_currency and t.group_id is null
       and t.occurred_on between month_start and month_end
       and t.category_id in (select b.category_id from public.budgets b
                              where b.user_id = uid and b.currency = p_currency);
  end if;

  select jsonb_build_object(
    'currency', p_currency,
    'from', p_from,
    'to', p_to,
    'has_accounts', exists (select 1 from public.accounts where user_id = uid),
    'has_transactions', exists (select 1 from public.transactions where user_id = uid),

    -- Balance per currency (all currencies the user holds), never summed together.
    'balances', coalesce((
      select jsonb_agg(jsonb_build_object('currency', currency, 'balance', total) order by currency)
      from (select ab.currency, sum(ab.balance) as total
              from public.account_balances ab
              join public.accounts a on a.id = ab.account_id
             where a.user_id = uid and not a.is_archived
             group by ab.currency) s), '[]'::jsonb),

    'summary', jsonb_build_object(
      'balance', coalesce((select sum(ab.balance) from public.account_balances ab
                            join public.accounts a on a.id = ab.account_id
                           where a.user_id = uid and not a.is_archived and ab.currency = p_currency), 0),
      'income', coalesce((select sum(amount) from public.transactions
                           where user_id = uid and type = 'income' and currency = p_currency
                             and group_id is null and occurred_on between p_from and p_to), 0),
      'expense', coalesce((select sum(amount) from public.transactions
                            where user_id = uid and type = 'expense' and currency = p_currency
                              and group_id is null and occurred_on between p_from and p_to), 0),
      'owed_to_me', coalesce((select sum(outstanding) from public.debt_balances
                               where user_id = uid and direction = 'owed_to_me'
                                 and currency = p_currency), 0),
      'i_owe', coalesce((select sum(outstanding) from public.debt_balances
                          where user_id = uid and direction = 'i_owe'
                            and currency = p_currency), 0),
      'overdue_debts', (select count(*) from public.debt_balances
                         where user_id = uid and status = 'overdue'),
      'budget_limit', budget_limit,
      'budget_spent', budget_spent
    ),

    'by_category', coalesce((
      select jsonb_agg(to_jsonb(c) order by c.total desc)
      from (select t.category_id, cat.slug, cat.name, cat.icon, cat.color_slot,
                   sum(t.amount) as total
              from public.transactions t
              left join public.transaction_categories cat on cat.id = t.category_id
             where t.user_id = uid and t.type = 'expense' and t.currency = p_currency
               and t.group_id is null and t.occurred_on between p_from and p_to
             group by t.category_id, cat.slug, cat.name, cat.icon, cat.color_slot) c), '[]'::jsonb),

    -- Last 6 months ending at the month of p_to.
    'income_vs_expense', (
      select jsonb_agg(jsonb_build_object('month', m.month, 'income', m.income, 'expense', m.expense) order by m.month)
      from (select g.month::date as month,
                   coalesce(sum(t.amount) filter (where t.type = 'income'), 0) as income,
                   coalesce(sum(t.amount) filter (where t.type = 'expense'), 0) as expense
              from generate_series(date_trunc('month', p_to) - interval '5 months',
                                   date_trunc('month', p_to), interval '1 month') g(month)
              left join public.transactions t
                on t.user_id = uid and t.currency = p_currency and t.group_id is null
               and t.type in ('income', 'expense')
               and date_trunc('month', t.occurred_on) = g.month
             group by g.month) m),

    -- Daily spending Mon–Sun for the week containing min(p_to, today).
    'weekly', (
      select jsonb_agg(jsonb_build_object('day', d.day, 'expense', d.expense) order by d.day)
      from (select g.day::date as day, coalesce(sum(t.amount), 0) as expense
              from generate_series(week_start, week_start + 6, interval '1 day') g(day)
              left join public.transactions t
                on t.user_id = uid and t.currency = p_currency and t.group_id is null
               and t.type = 'expense' and t.occurred_on = g.day::date
             group by g.day) d),

    -- 12-month trend of net cash flow (income − expense).
    'trend', (
      select jsonb_agg(jsonb_build_object('month', m.month, 'income', m.income, 'expense', m.expense,
                                          'net', m.income - m.expense) order by m.month)
      from (select g.month::date as month,
                   coalesce(sum(t.amount) filter (where t.type = 'income'), 0) as income,
                   coalesce(sum(t.amount) filter (where t.type = 'expense'), 0) as expense
              from generate_series(date_trunc('month', p_to) - interval '11 months',
                                   date_trunc('month', p_to), interval '1 month') g(month)
              left join public.transactions t
                on t.user_id = uid and t.currency = p_currency and t.group_id is null
               and t.type in ('income', 'expense')
               and date_trunc('month', t.occurred_on) = g.month
             group by g.month) m),

    -- Upcoming bills & debt deadlines (next 30 days + overdue), any currency.
    'upcoming', coalesce((
      select jsonb_agg(to_jsonb(u) order by u.due_date)
      from (
        (select 'bill' as kind, rt.id,
                coalesce(nullif(rt.merchant, ''), nullif(rt.description, ''), cat.name, 'Recurring') as title,
                rt.amount, rt.currency, rt.next_run_date as due_date, null::text as direction, rt.frequency
           from public.recurring_transactions rt
           left join public.transaction_categories cat on cat.id = rt.category_id
          where rt.user_id = uid and rt.type = 'expense' and rt.status = 'active'
            and rt.next_run_date <= current_date + 30
            and (rt.end_date is null or rt.next_run_date <= rt.end_date))
        union all
        (select 'debt', d.id, d.counterparty, d.outstanding, d.currency, d.due_date, d.direction, null
           from public.debt_balances d
          where d.user_id = uid and d.outstanding > 0 and d.due_date is not null
            and d.due_date <= current_date + 30)
        order by due_date
        limit 10) u), '[]'::jsonb)
  ) into result;

  return result;
end;
$$;

revoke execute on function public.dashboard(text, date, date) from public, anon;
grant execute on function public.dashboard(text, date, date) to authenticated;
