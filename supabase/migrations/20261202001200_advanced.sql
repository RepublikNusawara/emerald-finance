-- Stage 11 — Advanced: multi-currency, subscriptions, savings goals, calendar.
-- Conversions are read-time only: original transaction amounts and
-- currencies are never changed.

-- =================================================================== FX
create table public.exchange_rates (
  id         bigserial primary key,
  user_id    uuid references auth.users (id) on delete cascade,   -- null = shared market rate
  base       text not null check (base ~ '^[A-Z]{3}$'),
  quote      text not null check (quote ~ '^[A-Z]{3}$'),
  rate       numeric(24, 10) not null check (rate > 0),          -- 1 base = rate quote
  rate_date  date not null,
  source     text not null check (source in ('ecb', 'manual')),
  created_at timestamptz not null default now(),
  check (base <> quote),
  check ((source = 'ecb' and user_id is null) or (source = 'manual' and user_id is not null))
);
create unique index exchange_rates_uniq on public.exchange_rates
  (coalesce(user_id, '00000000-0000-0000-0000-000000000000'::uuid), source, base, quote, rate_date);
create index exchange_rates_lookup on public.exchange_rates (base, quote, rate_date desc);

alter table public.exchange_rates enable row level security;
create policy "Read market and own rates" on public.exchange_rates for select to authenticated
  using (user_id is null or user_id = auth.uid());
create policy "Insert own manual rates" on public.exchange_rates for insert to authenticated
  with check (user_id = auth.uid() and source = 'manual');
create policy "Update own manual rates" on public.exchange_rates for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid() and source = 'manual');
create policy "Delete own manual rates" on public.exchange_rates for delete to authenticated
  using (user_id = auth.uid());
revoke all on public.exchange_rates from anon;
grant select, insert, update, delete on public.exchange_rates to authenticated;
grant usage, select on sequence public.exchange_rates_id_seq to authenticated;

-- Best rate for 1 p_from in p_to on or before p_day.
-- Candidates: your manual rate (direct or inverse) and the ECB rate (EUR
-- cross). The most recent date wins; on the same date your manual rate wins.
create or replace function public.fx_rate_info(p_from text, p_to text, p_day date default current_date)
returns table (rate numeric, rate_date date, source text)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  f text := upper(p_from);
  t text := upper(p_to);
  d date := coalesce(p_day, current_date);
begin
  if f = t then
    rate := 1; rate_date := d; source := 'same'; return next; return;
  end if;
  return query
  select c.rate, c.rate_date, c.source from (
    (select r.rate as rate, r.rate_date, 'manual'::text as source, 0 as pri
       from public.exchange_rates r
      where r.source = 'manual' and r.user_id = auth.uid() and r.base = f and r.quote = t and r.rate_date <= d
      order by r.rate_date desc limit 1)
    union all
    (select 1 / r.rate, r.rate_date, 'manual', 0
       from public.exchange_rates r
      where r.source = 'manual' and r.user_id = auth.uid() and r.base = t and r.quote = f and r.rate_date <= d
      order by r.rate_date desc limit 1)
    union all
    (select case when f = 'EUR' then qt.rate else coalesce(qt.rate, 1) / fr.rate end,
            coalesce(fr.rate_date, qt.rate_date), 'ecb', 1
       from (select x.rate_date from public.exchange_rates x
              where x.source = 'ecb' and x.base = 'EUR' and x.rate_date <= d
                and (f = 'EUR' or exists (select 1 from public.exchange_rates y
                                           where y.source = 'ecb' and y.base = 'EUR' and y.quote = f and y.rate_date = x.rate_date))
                and (t = 'EUR' or exists (select 1 from public.exchange_rates y
                                           where y.source = 'ecb' and y.base = 'EUR' and y.quote = t and y.rate_date = x.rate_date))
              order by x.rate_date desc limit 1) dd
       left join public.exchange_rates fr on fr.source = 'ecb' and fr.base = 'EUR' and fr.quote = f and fr.rate_date = dd.rate_date
       left join public.exchange_rates qt on qt.source = 'ecb' and qt.base = 'EUR' and qt.quote = t and qt.rate_date = dd.rate_date
      where (f = 'EUR' or fr.rate is not null) and (t = 'EUR' or qt.rate is not null))
  ) c
  order by c.rate_date desc, c.pri
  limit 1;
end;
$$;

create or replace function public.convert_amount(p_amount numeric, p_from text, p_to text, p_day date default current_date)
returns numeric
language sql
stable
security invoker
set search_path = ''
as $$
  select round(p_amount * i.rate, public.currency_decimals(upper(p_to)))
    from public.fx_rate_info(p_from, p_to, p_day) i
$$;

-- Daily history of one pair (dates where a rate exists).
create or replace function public.fx_history(p_from text, p_to text, p_start date, p_end date default current_date)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('date', d.rate_date, 'rate', i.rate, 'source', i.source)
                            order by d.rate_date), '[]'::jsonb)
    from (select distinct rate_date from public.exchange_rates
           where rate_date between p_start and p_end
             and (user_id is null or user_id = auth.uid())) d
    cross join lateral public.fx_rate_info(p_from, p_to, d.rate_date) i
   where i.rate_date = d.rate_date
$$;

-- Latest rates from a base currency to a list of currencies.
create or replace function public.fx_latest(p_base text, p_quotes text[])
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('currency', q, 'rate', i.rate, 'date', i.rate_date, 'source', i.source)
                            order by q), '[]'::jsonb)
    from unnest(p_quotes) q
    left join lateral public.fx_rate_info(p_base, q, current_date) i on true
   where q <> upper(p_base)
$$;

create or replace function public.fx_status()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'latest_ecb_date', (select max(rate_date) from public.exchange_rates where source = 'ecb'),
    'ecb_days', (select count(distinct rate_date) from public.exchange_rates where source = 'ecb'),
    'manual_count', (select count(*) from public.exchange_rates where user_id = auth.uid()))
$$;

-- Everything the user holds, per currency and converted to one base currency.
create or replace function public.net_worth_in(p_base text)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  result jsonb;
begin
  if uid is null then raise exception 'Not authenticated' using errcode = '28000'; end if;
  with per as (
    select c.currency,
           coalesce((select sum(ab.balance) from public.account_balances ab join public.accounts a on a.id = ab.account_id
                      where a.user_id = uid and not a.is_archived and a.currency = c.currency), 0) as accounts,
           coalesce((select sum(outstanding) from public.debt_balances
                      where user_id = uid and currency = c.currency and direction = 'owed_to_me'), 0) as owed_to_me,
           coalesce((select sum(outstanding) from public.debt_balances
                      where user_id = uid and currency = c.currency and direction = 'i_owe'), 0) as i_owe
      from (select currency from public.accounts where user_id = uid and not is_archived
            union select currency from public.debt_balances where user_id = uid and outstanding > 0) c
  ),
  conv as (
    select per.*, per.accounts + per.owed_to_me - per.i_owe as total, i.rate, i.rate_date, i.source
      from per left join lateral public.fx_rate_info(per.currency, p_base, current_date) i on true
  )
  select jsonb_build_object(
    'base', upper(p_base),
    'items', coalesce(jsonb_agg(jsonb_build_object(
               'currency', currency, 'accounts', accounts, 'owed_to_me', owed_to_me, 'i_owe', i_owe,
               'total', total, 'rate', rate, 'rate_date', rate_date, 'source', source,
               'converted', case when rate is null then null
                                 else round(total * rate, public.currency_decimals(upper(p_base))) end)
             order by currency), '[]'::jsonb),
    'total', coalesce(sum(round(total * rate, public.currency_decimals(upper(p_base)))) filter (where rate is not null), 0),
    'missing', coalesce(jsonb_agg(currency) filter (where rate is null), '[]'::jsonb))
    into result
    from conv;
  return result;
end;
$$;

do $$
declare f text;
begin
  foreach f in array array[
    'public.fx_rate_info(text, text, date)', 'public.convert_amount(numeric, text, text, date)',
    'public.fx_history(text, text, date, date)', 'public.fx_latest(text, text[])',
    'public.fx_status()', 'public.net_worth_in(text)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

-- =================================================================== Subscriptions
alter table public.recurring_transactions
  add column is_subscription  boolean not null default false,
  add column subscription_kind text check (subscription_kind in
    ('streaming', 'music', 'fitness', 'software', 'cloud', 'news', 'gaming', 'other'));

create or replace function public.monthly_factor(p_freq text)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case p_freq
    when 'daily' then 365.25 / 12
    when 'weekly' then 52.0 / 12
    when 'biweekly' then 26.0 / 12
    when 'monthly' then 1
    when 'yearly' then 1.0 / 12
  end::numeric
$$;

create or replace function public.subscriptions_overview()
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'Not authenticated' using errcode = '28000'; end if;
  return jsonb_build_object(
    'subscriptions', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', r.id, 'name', coalesce(nullif(r.merchant, ''), nullif(r.description, ''), c.name, 'Subscription'),
               'merchant', r.merchant, 'description', r.description, 'kind', r.subscription_kind,
               'amount', r.amount, 'currency', r.currency, 'frequency', r.frequency, 'status', r.status,
               'next_payment', case when r.status = 'active' then r.next_run_date end,
               'account_id', r.account_id, 'account_name', a.name,
               'category_slug', c.slug, 'category_name', c.name, 'category_icon', c.icon,
               'monthly', round(r.amount * public.monthly_factor(r.frequency), 2),
               'yearly', round(r.amount * public.monthly_factor(r.frequency) * 12, 2))
             order by (r.status = 'active') desc, r.next_run_date)
        from public.recurring_transactions r
        left join public.accounts a on a.id = r.account_id
        left join public.transaction_categories c on c.id = r.category_id
       where r.user_id = uid and r.is_subscription and r.status in ('active', 'paused')), '[]'::jsonb),
    'totals', coalesce((
      select jsonb_agg(jsonb_build_object('currency', currency, 'monthly', m, 'yearly', round(m * 12, 2), 'count', n)
                       order by currency)
        from (select currency, round(sum(amount * public.monthly_factor(frequency)), 2) as m, count(*) as n
                from public.recurring_transactions
               where user_id = uid and is_subscription and status = 'active'
               group by currency) t), '[]'::jsonb),
    -- Recurring expenses not marked as subscriptions yet.
    'candidates', coalesce((
      select jsonb_agg(jsonb_build_object('id', r.id,
               'name', coalesce(nullif(r.merchant, ''), nullif(r.description, ''), c.name, '—'),
               'amount', r.amount, 'currency', r.currency, 'frequency', r.frequency)
             order by r.next_run_date)
        from public.recurring_transactions r
        left join public.transaction_categories c on c.id = r.category_id
       where r.user_id = uid and not r.is_subscription and r.type = 'expense' and r.status = 'active'), '[]'::jsonb)
  );
end;
$$;
revoke execute on function public.subscriptions_overview() from public, anon;
grant execute on function public.subscriptions_overview() to authenticated;

-- =================================================================== Savings goals
create table public.savings_goals (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name          text not null check (char_length(trim(name)) between 1 and 60),
  target_amount numeric(18, 2) not null check (target_amount > 0),
  currency      text not null check (currency ~ '^[A-Z]{3}$'),
  target_date   date,
  icon          text check (char_length(icon) <= 40),
  color_slot    int check (color_slot between 1 and 8),
  notes         text check (char_length(notes) <= 500),
  is_archived   boolean not null default false,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index savings_goals_user_idx on public.savings_goals (user_id);

create table public.goal_contributions (
  id             uuid primary key default gen_random_uuid(),
  goal_id        uuid not null references public.savings_goals (id) on delete cascade,
  user_id        uuid not null default auth.uid() references auth.users (id) on delete cascade,
  amount         numeric(18, 2) not null check (amount <> 0),   -- negative = withdrawal
  contributed_on date not null default current_date,
  note           text check (char_length(note) <= 200),
  created_at     timestamptz not null default now()
);
create index goal_contributions_goal_idx on public.goal_contributions (goal_id, contributed_on);

alter table public.savings_goals enable row level security;
alter table public.goal_contributions enable row level security;
do $$
declare t text;
begin
  foreach t in array array['savings_goals', 'goal_contributions'] loop
    execute format('create policy "Own rows: select" on public.%I for select to authenticated using (user_id = auth.uid())', t);
    execute format('create policy "Own rows: insert" on public.%I for insert to authenticated with check (user_id = auth.uid())', t);
    execute format('create policy "Own rows: update" on public.%I for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid())', t);
    execute format('create policy "Own rows: delete" on public.%I for delete to authenticated using (user_id = auth.uid())', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

create or replace function public.validate_goal()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.name := trim(new.name);
  new.currency := upper(new.currency);
  if round(new.target_amount, public.currency_decimals(new.currency)) <> new.target_amount then
    raise exception 'Invalid amount' using errcode = '22023';
  end if;
  if tg_op = 'UPDATE' then
    if new.currency <> old.currency and exists (select 1 from public.goal_contributions where goal_id = new.id) then
      raise exception 'Currency cannot change once contributions exist' using errcode = '23514';
    end if;
    new.updated_at := now();
  end if;
  return new;
end;
$$;
create trigger savings_goals_validate before insert or update on public.savings_goals
  for each row execute function public.validate_goal();

create or replace function public.validate_contribution()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  g record;
  bal numeric;
begin
  select * into g from public.savings_goals where id = new.goal_id for update;
  if not found or g.user_id <> new.user_id then
    raise exception 'Goal not found' using errcode = '23503';
  end if;
  if round(new.amount, public.currency_decimals(g.currency)) <> new.amount then
    raise exception 'Invalid amount' using errcode = '22023';
  end if;
  select coalesce(sum(amount), 0) into bal from public.goal_contributions
   where goal_id = new.goal_id and (tg_op = 'INSERT' or id <> new.id);
  if bal + new.amount < 0 then
    raise exception 'Withdrawal exceeds the saved balance (max %)', bal using errcode = '23514';
  end if;
  return new;
end;
$$;
create trigger goal_contributions_validate before insert or update on public.goal_contributions
  for each row execute function public.validate_contribution();

-- Deleting a deposit must not leave the balance negative.
create or replace function public.check_goal_balance()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from public.savings_goals g where g.id = old.goal_id) and
     (select coalesce(sum(amount), 0) from public.goal_contributions where goal_id = old.goal_id) < 0 then
    raise exception 'Removing this would make the saved balance negative' using errcode = '23514';
  end if;
  return null;
end;
$$;
create constraint trigger goal_contributions_balance after delete on public.goal_contributions
  deferrable initially immediate
  for each row execute function public.check_goal_balance();

revoke execute on function public.validate_goal() from public, anon, authenticated;
revoke execute on function public.validate_contribution() from public, anon, authenticated;
revoke execute on function public.check_goal_balance() from public, anon, authenticated;

create view public.savings_goal_balances
with (security_invoker = true) as
select g.*,
       coalesce(c.saved, 0) as saved,
       greatest(g.target_amount - coalesce(c.saved, 0), 0) as remaining,
       round(least(coalesce(c.saved, 0) / g.target_amount * 100, 100), 1) as pct,
       coalesce(c.n, 0) as contribution_count,
       c.last_on,
       case when g.target_date is null or coalesce(c.saved, 0) >= g.target_amount then null
            when g.target_date <= current_date then g.target_amount - coalesce(c.saved, 0)
            else round((g.target_amount - coalesce(c.saved, 0))
                       / greatest(1, ((extract(year from age(g.target_date, current_date)) * 12
                                      + extract(month from age(g.target_date, current_date)))::int
                                      + case when extract(day from age(g.target_date, current_date)) > 0 then 1 else 0 end)),
                       public.currency_decimals(g.currency)) end as monthly_needed
  from public.savings_goals g
  left join lateral (select sum(x.amount) as saved, count(*) as n, max(x.contributed_on) as last_on
                       from public.goal_contributions x where x.goal_id = g.id) c on true;
grant select on public.savings_goal_balances to authenticated;
revoke all on public.savings_goal_balances from anon;

alter table public.savings_goals replica identity full;
alter table public.goal_contributions replica identity full;
alter publication supabase_realtime add table public.savings_goals, public.goal_contributions;

-- =================================================================== Calendar
create or replace function public.financial_calendar(p_from date, p_to date)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'Not authenticated' using errcode = '28000'; end if;
  if p_to < p_from or p_to - p_from > 400 then
    raise exception 'Invalid date range' using errcode = '22023';
  end if;
  return coalesce((
    select jsonb_agg(to_jsonb(e) order by e.date, e.kind, e.title)
      from (
        -- Recurring income / bills / subscriptions (future occurrences).
        select occ.d as date,
               case when r.type = 'income' then 'income'
                    when r.is_subscription then 'subscription'
                    else 'bill' end as kind,
               coalesce(nullif(r.merchant, ''), nullif(r.description, ''), c.name, '—') as title,
               r.amount, r.currency, r.id as ref_id, r.frequency, null::text as direction
          from public.recurring_transactions r
          left join public.transaction_categories c on c.id = r.category_id
          cross join lateral (
            select public.recurring_occurrence(r.start_date, r.frequency, n) as d
              from generate_series(r.occurrences, r.occurrences + 400) n
          ) occ
         where r.user_id = uid and r.status = 'active'
           and occ.d between greatest(p_from, r.next_run_date) and p_to
           and (r.end_date is null or occ.d <= r.end_date)
        union all
        -- Personal debt deadlines (still open).
        select d.due_date, 'debt', d.counterparty, d.outstanding, d.currency, d.id, null, d.direction
          from public.debt_balances d
         where d.user_id = uid and d.outstanding > 0 and d.due_date between p_from and p_to
        union all
        -- Savings goal target dates.
        select g.target_date, 'goal', g.name, g.remaining, g.currency, g.id, null, null
          from public.savings_goal_balances g
         where g.user_id = uid and not g.is_archived and g.target_date between p_from and p_to
      ) e), '[]'::jsonb);
end;
$$;
revoke execute on function public.financial_calendar(date, date) from public, anon;
grant execute on function public.financial_calendar(date, date) to authenticated;

-- Column-level write grants for the new subscription fields.
grant insert (is_subscription, subscription_kind) on public.recurring_transactions to authenticated;
grant update (is_subscription, subscription_kind) on public.recurring_transactions to authenticated;
