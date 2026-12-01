-- Stage 03 — Finance core: accounts, categories, transactions, budgets,
-- debts, recurring bills + dashboard RPC.
--
-- Rules enforced here (not only in the app):
--   * every row is private to its owner (RLS on auth.uid())
--   * a transaction can only reference the owner's own accounts/categories
--   * a transaction's currency is always its account's currency
--   * transfers are a separate type and never count as income or expense
--   * amounts are never summed across currencies
--   * personal figures only use rows with group_id is null (groups: Stage 05)

-- ---------------------------------------------------------------------------
-- Accounts
-- ---------------------------------------------------------------------------
create table public.accounts (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name            text not null check (char_length(name) between 1 and 60),
  type            text not null default 'bank'
                    check (type in ('cash', 'bank', 'ewallet', 'credit_card', 'savings', 'investment', 'other')),
  currency        text not null check (currency ~ '^[A-Z]{3}$'),
  opening_balance numeric(18, 2) not null default 0,
  is_archived     boolean not null default false,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);
create index accounts_user_idx on public.accounts (user_id);

-- ---------------------------------------------------------------------------
-- Categories (user_id null = built-in, readable by everyone)
-- ---------------------------------------------------------------------------
create table public.categories (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid references auth.users (id) on delete cascade,
  kind        text not null check (kind in ('income', 'expense')),
  slug        text,
  name        text not null check (char_length(name) between 1 and 40),
  icon        text not null default 'category',
  color_slot  smallint check (color_slot between 1 and 8),
  sort_order  smallint not null default 100,
  created_at  timestamptz not null default now(),
  unique (user_id, kind, name)
);
create index categories_user_idx on public.categories (user_id);

insert into public.categories (user_id, kind, slug, name, icon, color_slot, sort_order) values
  (null, 'expense', 'food',          'Food & drink',   'restaurant',     1, 1),
  (null, 'expense', 'transport',     'Transport',      'directions_car', 2, 2),
  (null, 'expense', 'shopping',      'Shopping',       'shopping_bag',   3, 3),
  (null, 'expense', 'bills',         'Bills & utilities','receipt',      4, 4),
  (null, 'expense', 'housing',       'Housing',        'home',           5, 5),
  (null, 'expense', 'groceries',     'Groceries',      'grocery',        6, 6),
  (null, 'expense', 'entertainment', 'Entertainment',  'movie',          7, 7),
  (null, 'expense', 'health',        'Health',         'health',         8, 8),
  (null, 'expense', 'education',     'Education',      'school',      null, 9),
  (null, 'expense', 'travel',        'Travel',         'flight',      null, 10),
  (null, 'expense', 'other_expense', 'Other',          'more',        null, 99),
  (null, 'income',  'salary',        'Salary',         'payments',    null, 1),
  (null, 'income',  'business',      'Business',       'storefront',  null, 2),
  (null, 'income',  'investment',    'Investment',     'trending_up', null, 3),
  (null, 'income',  'gift',          'Gift',           'gift',        null, 4),
  (null, 'income',  'refund',        'Refund',         'undo',        null, 5),
  (null, 'income',  'other_income',  'Other',          'more',        null, 99);

-- ---------------------------------------------------------------------------
-- Transactions
-- ---------------------------------------------------------------------------
create table public.transactions (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid not null default auth.uid() references auth.users (id) on delete cascade,
  account_id          uuid not null references public.accounts (id) on delete cascade,
  type                text not null check (type in ('income', 'expense', 'transfer')),
  amount              numeric(18, 2) not null check (amount > 0),
  currency            text not null default 'XXX',
  category_id         uuid references public.categories (id) on delete set null,
  description         text check (char_length(description) <= 140),
  occurred_on         date not null default current_date,
  transfer_account_id uuid references public.accounts (id) on delete cascade,
  transfer_amount     numeric(18, 2) check (transfer_amount > 0),
  group_id            uuid,  -- shared group expense (FK added in Stage 05)
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint transfer_shape check (
    (type = 'transfer' and transfer_account_id is not null and transfer_amount is not null
       and category_id is null and transfer_account_id <> account_id)
    or (type <> 'transfer' and transfer_account_id is null and transfer_amount is null)
  )
);
create index transactions_user_date_idx on public.transactions (user_id, occurred_on desc, created_at desc);
create index transactions_account_idx on public.transactions (account_id);
create index transactions_transfer_idx on public.transactions (transfer_account_id);
create index transactions_category_idx on public.transactions (category_id);

-- ---------------------------------------------------------------------------
-- Budgets (monthly; category_id null = overall budget for that currency)
-- ---------------------------------------------------------------------------
create table public.budgets (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  category_id uuid references public.categories (id) on delete cascade,
  currency    text not null check (currency ~ '^[A-Z]{3}$'),
  amount      numeric(18, 2) not null check (amount > 0),
  created_at  timestamptz not null default now(),
  unique nulls not distinct (user_id, category_id, currency)
);
create index budgets_category_idx on public.budgets (category_id);

-- ---------------------------------------------------------------------------
-- Personal debts (IOUs). Group balances come from groups in Stage 05.
-- ---------------------------------------------------------------------------
create table public.debts (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  direction     text not null check (direction in ('owed_to_me', 'i_owe')),
  counterparty  text not null check (char_length(counterparty) between 1 and 60),
  amount        numeric(18, 2) not null check (amount > 0),
  currency      text not null check (currency ~ '^[A-Z]{3}$'),
  due_date      date,
  note          text check (char_length(note) <= 140),
  is_settled    boolean not null default false,
  created_at    timestamptz not null default now()
);
create index debts_user_idx on public.debts (user_id);

-- ---------------------------------------------------------------------------
-- Recurring bills
-- ---------------------------------------------------------------------------
create table public.recurring_bills (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name          text not null check (char_length(name) between 1 and 60),
  amount        numeric(18, 2) not null check (amount > 0),
  currency      text not null check (currency ~ '^[A-Z]{3}$'),
  category_id   uuid references public.categories (id) on delete set null,
  account_id    uuid references public.accounts (id) on delete set null,
  frequency     text not null default 'monthly' check (frequency in ('weekly', 'monthly', 'yearly')),
  next_due_date date not null,
  is_active     boolean not null default true,
  created_at    timestamptz not null default now()
);
create index recurring_bills_user_idx on public.recurring_bills (user_id);
create index recurring_bills_category_idx on public.recurring_bills (category_id);
create index recurring_bills_account_idx on public.recurring_bills (account_id);

-- ---------------------------------------------------------------------------
-- Integrity triggers (ownership, currency, category kind)
-- ---------------------------------------------------------------------------
create or replace function public.validate_transaction()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  src record;
  dst record;
  cat record;
begin
  select user_id, currency into src from public.accounts where id = new.account_id;
  if not found or src.user_id <> new.user_id then
    raise exception 'Account not found' using errcode = '23503';
  end if;
  new.currency := src.currency;

  if new.type = 'transfer' then
    select user_id, currency into dst from public.accounts where id = new.transfer_account_id;
    if not found or dst.user_id <> new.user_id then
      raise exception 'Destination account not found' using errcode = '23503';
    end if;
    if dst.currency = src.currency then
      new.transfer_amount := new.amount;  -- same currency: always equal
    elsif new.transfer_amount is null then
      raise exception 'Received amount is required for cross-currency transfers' using errcode = '23514';
    end if;
    new.category_id := null;
  else
    new.transfer_account_id := null;
    new.transfer_amount := null;
    if new.category_id is not null then
      select user_id, kind into cat from public.categories where id = new.category_id;
      if not found or (cat.user_id is not null and cat.user_id <> new.user_id) then
        raise exception 'Category not found' using errcode = '23503';
      end if;
      if cat.kind <> new.type then
        raise exception 'Category does not match transaction type' using errcode = '23514';
      end if;
    end if;
  end if;

  new.updated_at := now();
  return new;
end;
$$;

create trigger transactions_validate
  before insert or update on public.transactions
  for each row execute function public.validate_transaction();

create or replace function public.validate_owned_refs()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  owner uuid;
  has_account boolean := tg_table_name = 'recurring_bills';
begin
  if new.category_id is not null then
    select user_id into owner from public.categories where id = new.category_id;
    if not found or (owner is not null and owner <> new.user_id) then
      raise exception 'Category not found' using errcode = '23503';
    end if;
  end if;
  if has_account and (to_jsonb(new) ->> 'account_id') is not null then
    select user_id into owner from public.accounts where id = (to_jsonb(new) ->> 'account_id')::uuid;
    if not found or owner <> new.user_id then
      raise exception 'Account not found' using errcode = '23503';
    end if;
  end if;
  return new;
end;
$$;

create trigger budgets_validate before insert or update on public.budgets
  for each row execute function public.validate_owned_refs();
create trigger recurring_bills_validate before insert or update on public.recurring_bills
  for each row execute function public.validate_owned_refs();

create trigger accounts_set_updated_at before update on public.accounts
  for each row execute function public.set_updated_at();

-- Changing an account's currency would silently re-label its history.
create or replace function public.lock_account_currency()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.currency <> old.currency
     and exists (select 1 from public.transactions t
                 where t.account_id = old.id or t.transfer_account_id = old.id) then
    raise exception 'Currency cannot change once the account has transactions' using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger accounts_lock_currency before update of currency on public.accounts
  for each row execute function public.lock_account_currency();

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.accounts enable row level security;
alter table public.categories enable row level security;
alter table public.transactions enable row level security;
alter table public.budgets enable row level security;
alter table public.debts enable row level security;
alter table public.recurring_bills enable row level security;

do $$
declare t text;
begin
  foreach t in array array['accounts', 'transactions', 'budgets', 'debts', 'recurring_bills'] loop
    execute format('create policy "Own rows: select" on public.%I for select to authenticated using ((select auth.uid()) = user_id)', t);
    execute format('create policy "Own rows: insert" on public.%I for insert to authenticated with check ((select auth.uid()) = user_id)', t);
    execute format('create policy "Own rows: update" on public.%I for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id)', t);
    execute format('create policy "Own rows: delete" on public.%I for delete to authenticated using ((select auth.uid()) = user_id)', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

create policy "Categories: read built-in and own" on public.categories
  for select to authenticated using (user_id is null or (select auth.uid()) = user_id);
create policy "Categories: insert own" on public.categories
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Categories: update own" on public.categories
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "Categories: delete own" on public.categories
  for delete to authenticated using ((select auth.uid()) = user_id);
revoke all on public.categories from anon;
grant select, insert, update, delete on public.categories to authenticated;

-- ---------------------------------------------------------------------------
-- Balances (security_invoker → RLS of the caller applies)
-- ---------------------------------------------------------------------------
create view public.account_balances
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
    as balance
from public.accounts a;

grant select on public.account_balances to authenticated;
revoke all on public.account_balances from anon;

-- ---------------------------------------------------------------------------
-- Dashboard RPC — all figures for ONE currency (never mixed).
-- ---------------------------------------------------------------------------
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
      'owed_to_me', coalesce((select sum(amount) from public.debts
                               where user_id = uid and direction = 'owed_to_me'
                                 and currency = p_currency and not is_settled), 0),
      'i_owe', coalesce((select sum(amount) from public.debts
                          where user_id = uid and direction = 'i_owe'
                            and currency = p_currency and not is_settled), 0),
      'budget_limit', budget_limit,
      'budget_spent', budget_spent
    ),

    'by_category', coalesce((
      select jsonb_agg(to_jsonb(c) order by c.total desc)
      from (select t.category_id, cat.slug, cat.name, cat.icon, cat.color_slot,
                   sum(t.amount) as total
              from public.transactions t
              left join public.categories cat on cat.id = t.category_id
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
        (select 'bill' as kind, b.id, b.name as title, b.amount, b.currency,
                b.next_due_date as due_date, null::text as direction, b.frequency
           from public.recurring_bills b
          where b.user_id = uid and b.is_active and b.next_due_date <= current_date + 30)
        union all
        (select 'debt', d.id, d.counterparty, d.amount, d.currency, d.due_date, d.direction, null
           from public.debts d
          where d.user_id = uid and not d.is_settled and d.due_date is not null
            and d.due_date <= current_date + 30)
        order by due_date
        limit 10) u), '[]'::jsonb)
  ) into result;

  return result;
end;
$$;

revoke execute on function public.dashboard(text, date, date) from public, anon;
grant execute on function public.dashboard(text, date, date) to authenticated;

-- ---------------------------------------------------------------------------
-- Realtime: dashboard refreshes when these tables change.
-- ---------------------------------------------------------------------------
alter table public.transactions replica identity full;
alter table public.accounts replica identity full;
alter table public.budgets replica identity full;
alter table public.debts replica identity full;
alter table public.recurring_bills replica identity full;

alter publication supabase_realtime add table
  public.transactions, public.accounts, public.budgets, public.debts, public.recurring_bills;
