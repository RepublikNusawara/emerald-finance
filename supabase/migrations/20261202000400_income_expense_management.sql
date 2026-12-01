-- Stage 04 — Income & expense management
--   * categories → transaction_categories with the Stage 04 category lists
--   * transactions: merchant, notes, receipt/attachment, recurring link, search
--   * recurring_transactions (daily/weekly/biweekly/monthly/yearly) executed
--     server-side by pg_cron, with pause / edit / cancel
--   * private "attachments" storage bucket
-- Money is numeric(18,2) end-to-end (decimal-safe); the app sends amounts
-- as decimal strings and all totals are computed in SQL.

-- ---------------------------------------------------------------------------
-- Categories
-- ---------------------------------------------------------------------------
alter table public.categories rename to transaction_categories;

-- No user data exists yet; replace the built-in list with the Stage 04 list.
delete from public.transaction_categories where user_id is null;

insert into public.transaction_categories (user_id, kind, slug, name, icon, color_slot, sort_order) values
  (null, 'income',  'salary',         'Salary',          'payments',       null, 1),
  (null, 'income',  'business',       'Business',        'storefront',     null, 2),
  (null, 'income',  'freelance',      'Freelance',       'laptop',         null, 3),
  (null, 'income',  'investment',     'Investment',      'trending_up',    null, 4),
  (null, 'income',  'dividend',       'Dividend',        'pie',            null, 5),
  (null, 'income',  'bonus',          'Bonus',           'star',           null, 6),
  (null, 'income',  'rental_income',  'Rental Income',   'key',            null, 7),
  (null, 'income',  'other_income',   'Other Income',    'more',           null, 99),
  (null, 'expense', 'food',           'Food & Drinks',   'restaurant',     1, 1),
  (null, 'expense', 'transport',      'Transportation',  'directions_car', 2, 2),
  (null, 'expense', 'shopping',       'Shopping',        'shopping_bag',   3, 3),
  (null, 'expense', 'housing',        'Housing',         'home',           5, 4),
  (null, 'expense', 'utilities',      'Utilities',       'bolt',           4, 5),
  (null, 'expense', 'entertainment',  'Entertainment',   'movie',          7, 6),
  (null, 'expense', 'health',         'Health',          'health',         8, 7),
  (null, 'expense', 'education',      'Education',       'school',      null, 8),
  (null, 'expense', 'family',         'Family',          'family',         6, 9),
  (null, 'expense', 'travel',         'Travel',          'flight',      null, 10),
  (null, 'expense', 'investment',     'Investment',      'trending_up', null, 11),
  (null, 'expense', 'others',         'Others',          'more',        null, 99);

-- ---------------------------------------------------------------------------
-- Recurring schedules
-- ---------------------------------------------------------------------------
create or replace function public.recurring_occurrence(p_start date, p_freq text, p_n int)
returns date
language sql
immutable
set search_path = ''
as $$
  select case p_freq
    when 'daily'    then p_start + p_n
    when 'weekly'   then p_start + 7 * p_n
    when 'biweekly' then p_start + 14 * p_n
    when 'monthly'  then (p_start + make_interval(months => p_n))::date
    when 'yearly'   then (p_start + make_interval(years => p_n))::date
  end
$$;

create table public.recurring_transactions (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  type          text not null check (type in ('income', 'expense')),
  account_id    uuid not null references public.accounts (id) on delete cascade,
  category_id   uuid references public.transaction_categories (id) on delete set null,
  amount        numeric(18, 2) not null check (amount > 0),
  currency      text not null default 'XXX',
  description   text check (char_length(description) <= 140),
  merchant      text check (char_length(merchant) <= 80),
  notes         text check (char_length(notes) <= 500),
  frequency     text not null check (frequency in ('daily', 'weekly', 'biweekly', 'monthly', 'yearly')),
  start_date    date not null default current_date,
  end_date      date,
  occurrences   integer not null default 0,
  next_run_date date not null default current_date,
  status        text not null default 'active' check (status in ('active', 'paused', 'cancelled', 'ended')),
  last_run_date date,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint recurring_end_after_start check (end_date is null or end_date >= start_date)
);
create index recurring_user_idx on public.recurring_transactions (user_id);
create index recurring_due_idx on public.recurring_transactions (status, next_run_date);
create index recurring_account_idx on public.recurring_transactions (account_id);
create index recurring_category_idx on public.recurring_transactions (category_id);

create or replace function public.validate_recurring()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  acc record;
  cat record;
begin
  select user_id, currency into acc from public.accounts where id = new.account_id;
  if not found or acc.user_id <> new.user_id then
    raise exception 'Account not found' using errcode = '23503';
  end if;
  new.currency := acc.currency;

  if new.category_id is not null then
    select user_id, kind into cat from public.transaction_categories where id = new.category_id;
    if not found or (cat.user_id is not null and cat.user_id <> new.user_id) then
      raise exception 'Category not found' using errcode = '23503';
    end if;
    if cat.kind <> new.type then
      raise exception 'Category does not match transaction type' using errcode = '23514';
    end if;
  end if;

  if tg_op = 'INSERT' then
    new.occurrences := 0;
    new.last_run_date := null;
  elsif new.start_date is distinct from old.start_date
        or new.frequency is distinct from old.frequency then
    -- Schedule changed: start counting again from the new start date.
    new.occurrences := 0;
  end if;

  new.next_run_date := public.recurring_occurrence(new.start_date, new.frequency, new.occurrences);
  if new.status = 'active' and new.end_date is not null and new.next_run_date > new.end_date then
    new.status := 'ended';
  end if;
  new.updated_at := now();
  return new;
end;
$$;

create trigger recurring_validate
  before insert or update on public.recurring_transactions
  for each row execute function public.validate_recurring();

alter table public.recurring_transactions enable row level security;
create policy "Own rows: select" on public.recurring_transactions
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Own rows: insert" on public.recurring_transactions
  for insert to authenticated with check ((select auth.uid()) = user_id and status in ('active', 'paused'));
create policy "Own rows: update" on public.recurring_transactions
  for update to authenticated using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id and status in ('active', 'paused', 'cancelled', 'ended'));
create policy "Own rows: delete" on public.recurring_transactions
  for delete to authenticated using ((select auth.uid()) = user_id);

revoke all on public.recurring_transactions from anon, authenticated;
grant select, delete on public.recurring_transactions to authenticated;
grant insert (type, account_id, category_id, amount, description, merchant, notes,
              frequency, start_date, end_date, status)
  on public.recurring_transactions to authenticated;
grant update (type, account_id, category_id, amount, description, merchant, notes,
              frequency, start_date, end_date, status)
  on public.recurring_transactions to authenticated;

-- ---------------------------------------------------------------------------
-- Transactions: new fields
-- ---------------------------------------------------------------------------
alter table public.transactions
  add column merchant text check (char_length(merchant) <= 80),
  add column notes text check (char_length(notes) <= 500),
  add column attachment_path text check (char_length(attachment_path) <= 300),
  add column recurring_id uuid references public.recurring_transactions (id) on delete set null,
  add column search_text text generated always as (
    lower(coalesce(description, '') || ' ' || coalesce(merchant, '') || ' ' || coalesce(notes, ''))
  ) stored;

create index transactions_recurring_idx on public.transactions (recurring_id);
create unique index transactions_recurring_once
  on public.transactions (recurring_id, occurred_on) where recurring_id is not null;

create or replace function public.validate_transaction()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  src record;
  dst record;
  cat record;
  rec_owner uuid;
begin
  select user_id, currency into src from public.accounts where id = new.account_id;
  if not found or src.user_id <> new.user_id then
    raise exception 'Account not found' using errcode = '23503';
  end if;
  new.currency := src.currency;

  if new.attachment_path is not null
     and split_part(new.attachment_path, '/', 1) <> new.user_id::text then
    raise exception 'Invalid attachment' using errcode = '23514';
  end if;

  if new.recurring_id is not null then
    select user_id into rec_owner from public.recurring_transactions where id = new.recurring_id;
    if not found or rec_owner <> new.user_id then
      raise exception 'Recurring schedule not found' using errcode = '23503';
    end if;
  end if;

  if new.type = 'transfer' then
    select user_id, currency into dst from public.accounts where id = new.transfer_account_id;
    if not found or dst.user_id <> new.user_id then
      raise exception 'Destination account not found' using errcode = '23503';
    end if;
    if dst.currency = src.currency then
      new.transfer_amount := new.amount;
    elsif new.transfer_amount is null then
      raise exception 'Received amount is required for cross-currency transfers' using errcode = '23514';
    end if;
    new.category_id := null;
    new.merchant := null;
  else
    new.transfer_account_id := null;
    new.transfer_amount := null;
    if new.type = 'income' then
      new.merchant := null;
    end if;
    if new.category_id is not null then
      select user_id, kind into cat from public.transaction_categories where id = new.category_id;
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

-- Budgets only now (recurring_bills is replaced by recurring_transactions).
create or replace function public.validate_owned_refs()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  owner uuid;
begin
  if new.category_id is not null then
    select user_id into owner from public.transaction_categories where id = new.category_id;
    if not found or (owner is not null and owner <> new.user_id) then
      raise exception 'Category not found' using errcode = '23503';
    end if;
  end if;
  return new;
end;
$$;

alter publication supabase_realtime drop table public.recurring_bills;
drop table public.recurring_bills;

alter table public.recurring_transactions replica identity full;
alter publication supabase_realtime add table public.recurring_transactions;

-- ---------------------------------------------------------------------------
-- Recurring engine
-- ---------------------------------------------------------------------------
create or replace function public._process_recurring(p_uid uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
  due date;
  n integer;
  created integer := 0;
  guard integer;
  inserted integer;
begin
  for r in
    select * from public.recurring_transactions
     where status = 'active'
       and next_run_date <= current_date
       and (p_uid is null or user_id = p_uid)
     for update skip locked
  loop
    n := r.occurrences;
    due := r.next_run_date;
    guard := 0;
    while due <= current_date and (r.end_date is null or due <= r.end_date) and guard < 400 loop
      insert into public.transactions
        (user_id, account_id, type, amount, category_id, description, merchant, notes, occurred_on, recurring_id)
      values
        (r.user_id, r.account_id, r.type, r.amount, r.category_id, r.description, r.merchant, r.notes, due, r.id)
      on conflict (recurring_id, occurred_on) where recurring_id is not null do nothing;
      get diagnostics inserted = row_count;
      created := created + inserted;
      n := n + 1;
      due := public.recurring_occurrence(r.start_date, r.frequency, n);
      guard := guard + 1;
    end loop;

    update public.recurring_transactions
       set occurrences = n,
           last_run_date = current_date
     where id = r.id;
  end loop;
  return created;
end;
$$;

revoke execute on function public._process_recurring(uuid) from public, anon, authenticated;

-- Called by the app right after saving a schedule (only the caller's rows).
create or replace function public.process_my_recurring()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;
  return public._process_recurring(auth.uid());
end;
$$;

revoke execute on function public.process_my_recurring() from public, anon;
grant execute on function public.process_my_recurring() to authenticated;

-- Called by pg_cron for everyone.
create or replace function public.process_recurring_all()
returns integer
language sql
security definer
set search_path = ''
as $$ select public._process_recurring(null) $$;

revoke execute on function public.process_recurring_all() from public, anon, authenticated;

create extension if not exists pg_cron;
select cron.schedule('process-recurring-transactions', '5 * * * *', 'select public.process_recurring_all()');

-- ---------------------------------------------------------------------------
-- Attachments (private): attachments/<uid>/<file>
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('attachments', 'attachments', false, 10485760,
        array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'application/pdf'])
on conflict (id) do nothing;

create policy "Attachment owners can read" on storage.objects for select to authenticated
  using (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "Attachment owners can upload" on storage.objects for insert to authenticated
  with check (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "Attachment owners can update" on storage.objects for update to authenticated
  using (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "Attachment owners can delete" on storage.objects for delete to authenticated
  using (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- ---------------------------------------------------------------------------
-- Dashboard: categories table renamed; upcoming uses recurring_transactions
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
