-- Stage 09 — Budget management
--
-- A budget = name + optional category (null = all personal expenses) +
-- amount/currency + start date, optional end date and a recurrence
-- (none | weekly | monthly | yearly). Spending is computed on the server and
-- counts ONLY personal expense transactions: type = 'expense', no group_id.
-- Transfers (type = 'transfer'), debt movements and group expenses never count.

alter table public.budgets drop constraint if exists budgets_user_id_category_id_currency_key;
do $$
declare c text;
begin
  for c in select conname from pg_constraint
            where conrelid = 'public.budgets'::regclass and contype = 'u' loop
    execute format('alter table public.budgets drop constraint %I', c);
  end loop;
end $$;

alter table public.budgets
  add column name        text,
  add column start_date  date not null default date_trunc('month', current_date)::date,
  add column end_date    date,
  add column recurrence  text not null default 'monthly'
                         check (recurrence in ('none', 'weekly', 'monthly', 'yearly')),
  add column updated_at  timestamptz not null default now(),
  add constraint budgets_name_check check (name is null or char_length(trim(name)) between 1 and 60),
  add constraint budgets_dates_check check (end_date is null or end_date >= start_date),
  add constraint budgets_once_needs_end check (recurrence <> 'none' or end_date is not null);
create index budgets_user_idx on public.budgets (user_id, currency);

drop trigger if exists budgets_validate on public.budgets;

create or replace function public.validate_budget()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare c record;
begin
  new.currency := upper(new.currency);
  new.name := nullif(trim(new.name), '');
  if round(new.amount, public.currency_decimals(new.currency)) <> new.amount then
    raise exception 'Invalid amount' using errcode = '22023';
  end if;
  if new.category_id is not null then
    select * into c from public.transaction_categories where id = new.category_id;
    if not found or (c.user_id is not null and c.user_id <> new.user_id) then
      raise exception 'Category not found' using errcode = '23503';
    end if;
    if c.kind <> 'expense' then
      raise exception 'Budgets can only use expense categories' using errcode = '23514';
    end if;
  end if;
  if tg_op = 'UPDATE' then
    new.updated_at := now();
  end if;
  return new;
end;
$$;
revoke execute on function public.validate_budget() from public, anon, authenticated;

create trigger budgets_validate before insert or update on public.budgets
  for each row execute function public.validate_budget();

-- ---------------------------------------------------------------- periods
-- The budget period containing p_day, or no row when the budget is not
-- running on that day (not started yet, or ended).
create or replace function public.budget_period(
  p_start date, p_end date, p_recurrence text, p_day date,
  out period_start date, out period_end date)
returns setof record
language plpgsql
immutable
set search_path = ''
as $$
declare
  k int;
  ps date;
  pe date;
begin
  if p_day < p_start then return; end if;
  if p_recurrence = 'none' then
    if p_end is null or p_day > p_end then return; end if;
    period_start := p_start; period_end := p_end;
    return next; return;
  elsif p_recurrence = 'weekly' then
    k := (p_day - p_start) / 7;
    ps := p_start + 7 * k;
    pe := ps + 6;
  elsif p_recurrence = 'monthly' then
    k := (extract(year from p_day)::int - extract(year from p_start)::int) * 12
       + extract(month from p_day)::int - extract(month from p_start)::int;
    if (p_start + make_interval(months => k))::date > p_day then k := k - 1; end if;
    ps := (p_start + make_interval(months => k))::date;
    pe := (p_start + make_interval(months => k + 1))::date - 1;
  else -- yearly
    k := extract(year from p_day)::int - extract(year from p_start)::int;
    if (p_start + make_interval(years => k))::date > p_day then k := k - 1; end if;
    ps := (p_start + make_interval(years => k))::date;
    pe := (p_start + make_interval(years => k + 1))::date - 1;
  end if;
  if p_end is not null then
    if ps > p_end then return; end if;
    pe := least(pe, p_end);
  end if;
  period_start := ps; period_end := pe;
  return next;
end;
$$;

-- Eligible personal spending for one budget scope.
create or replace function public.budget_spent(
  p_user uuid, p_currency text, p_category uuid, p_from date, p_to date)
returns numeric
language sql
stable
set search_path = ''
as $$
  select coalesce(sum(t.amount), 0)
    from public.transactions t
   where t.user_id = p_user
     and t.type = 'expense'          -- never transfers or income
     and t.group_id is null          -- never group expenses
     and t.currency = p_currency
     and (p_category is null or t.category_id = p_category)
     and t.occurred_on between p_from and p_to
$$;

-- ---------------------------------------------------------------- overview
create or replace function public.budgets_overview(p_day date default current_date)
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
  if uid is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;

  with b as (
    select bu.*, c.slug as category_slug, c.name as category_name, c.icon as category_icon,
           c.color_slot as category_color, cur.period_start, cur.period_end,
           prev.period_start as prev_start, prev.period_end as prev_end
      from public.budgets bu
      left join public.transaction_categories c on c.id = bu.category_id
      left join lateral public.budget_period(bu.start_date, bu.end_date, bu.recurrence, p_day) cur on true
      left join lateral public.budget_period(bu.start_date, bu.end_date, bu.recurrence, cur.period_start - 1) prev
             on cur.period_start is not null and bu.recurrence <> 'none'
     where bu.user_id = uid
  ),
  s as (
    select b.*,
           case when b.period_start is null then null
                else public.budget_spent(uid, b.currency, b.category_id, b.period_start, b.period_end) end as spent,
           case when b.prev_start is null then null
                else public.budget_spent(uid, b.currency, b.category_id, b.prev_start, b.prev_end) end as prev_spent
      from b
  ),
  x as (
    select s.*,
           s.amount - coalesce(s.spent, 0) as remaining,
           case when s.spent is null then null else round(s.spent * 100 / s.amount, 1) end as pct,
           case
             when s.spent is null then null
             when s.spent > s.amount then 'exceeded'
             when s.spent >= s.amount then 'reached'
             when s.spent >= s.amount * 0.9 then 'p90'
             when s.spent >= s.amount * 0.8 then 'p80'
           end as alert,
           case
             when s.period_start is not null then 'active'
             when p_day < s.start_date then 'upcoming'
             else 'ended'
           end as state
      from s
  )
  select jsonb_build_object(
    'day', p_day,
    'budgets', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', x.id, 'name', x.name, 'category_id', x.category_id,
               'category_slug', x.category_slug, 'category_name', x.category_name,
               'category_icon', x.category_icon, 'category_color', x.category_color,
               'amount', x.amount, 'currency', x.currency,
               'start_date', x.start_date, 'end_date', x.end_date, 'recurrence', x.recurrence,
               'state', x.state, 'period_start', x.period_start, 'period_end', x.period_end,
               'spent', x.spent, 'remaining', x.remaining, 'pct', x.pct, 'alert', x.alert,
               'prev_start', x.prev_start, 'prev_end', x.prev_end, 'prev_spent', x.prev_spent)
             order by (x.state = 'active') desc, x.pct desc nulls last, x.created_at)
        from x), '[]'::jsonb),
    -- Per currency over budgets running today. "spent" counts each eligible
    -- expense once even when budgets overlap (e.g. an overall + a food budget).
    'totals', coalesce((
      select jsonb_agg(jsonb_build_object(
               'currency', t.currency, 'allocated', t.allocated, 'spent', t.spent,
               'remaining', t.allocated - t.spent,
               'pct', case when t.allocated > 0 then round(t.spent * 100 / t.allocated, 1) else 0 end,
               'count', t.n) order by t.currency)
        from (
          select a.currency, sum(a.amount) as allocated, count(*) as n,
                 coalesce((
                   select sum(tr.amount) from public.transactions tr
                    where tr.user_id = uid and tr.type = 'expense' and tr.group_id is null
                      and tr.currency = a.currency
                      and exists (select 1 from x b2
                                   where b2.state = 'active' and b2.currency = tr.currency
                                     and (b2.category_id is null or b2.category_id = tr.category_id)
                                     and tr.occurred_on between b2.period_start and b2.period_end)), 0) as spent
            from x a
           where a.state = 'active'
           group by a.currency) t), '[]'::jsonb),
    'alerts', coalesce((
      select jsonb_agg(jsonb_build_object('id', x.id, 'alert', x.alert, 'pct', x.pct)
             order by x.pct desc)
        from x where x.alert is not null), '[]'::jsonb)
  ) into result;
  return result;
end;
$$;

-- ---------------------------------------------------------------- analytics
-- This month vs last month by category, and 6-month spending vs budget, in
-- one currency. Personal expenses only.
create or replace function public.budget_analytics(p_currency text, p_month date default current_date)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  m0 date := date_trunc('month', p_month)::date;
  m1 date := (date_trunc('month', p_month) - interval '1 month')::date;
  result jsonb;
begin
  if uid is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;
  select jsonb_build_object(
    'currency', p_currency,
    'month', m0,
    'this_month', public.budget_spent(uid, p_currency, null, m0, (m0 + interval '1 month')::date - 1),
    'last_month', public.budget_spent(uid, p_currency, null, m1, m0 - 1),
    'categories', coalesce((
      select jsonb_agg(to_jsonb(c) order by c.this_month desc, c.last_month desc)
        from (
          select t.category_id, cat.slug, cat.name, cat.icon, cat.color_slot,
                 coalesce(sum(t.amount) filter (where t.occurred_on >= m0), 0) as this_month,
                 coalesce(sum(t.amount) filter (where t.occurred_on < m0), 0) as last_month
            from public.transactions t
            left join public.transaction_categories cat on cat.id = t.category_id
           where t.user_id = uid and t.type = 'expense' and t.group_id is null
             and t.currency = p_currency
             and t.occurred_on >= m1 and t.occurred_on < (m0 + interval '1 month')::date
           group by t.category_id, cat.slug, cat.name, cat.icon, cat.color_slot) c), '[]'::jsonb),
    -- Month by month: actual personal spending vs the monthly budgets that
    -- ran that month (overall budgets if any, else the sum of category budgets).
    'months', (
      select jsonb_agg(jsonb_build_object('month', g.m, 'spent', g.spent, 'budget', g.budget) order by g.m)
        from (
          select gm::date as m,
                 public.budget_spent(uid, p_currency, null, gm::date, (gm + interval '1 month')::date - 1) as spent,
                 coalesce(
                   (select sum(b.amount) from public.budgets b
                     where b.user_id = uid and b.currency = p_currency and b.recurrence = 'monthly'
                       and b.category_id is null
                       and exists (select 1 from public.budget_period(b.start_date, b.end_date, b.recurrence,
                                                                    (gm + interval '14 days')::date))),
                   (select sum(b.amount) from public.budgets b
                     where b.user_id = uid and b.currency = p_currency and b.recurrence = 'monthly'
                       and exists (select 1 from public.budget_period(b.start_date, b.end_date, b.recurrence,
                                                                    (gm + interval '14 days')::date)))) as budget
            from generate_series(m0 - interval '5 months', m0, interval '1 month') gm) g)
  ) into result;
  return result;
end;
$$;

revoke execute on function public.budgets_overview(date) from public, anon;
grant execute on function public.budgets_overview(date) to authenticated;
revoke execute on function public.budget_analytics(text, date) from public, anon;
grant execute on function public.budget_analytics(text, date) to authenticated;
revoke execute on function public.budget_spent(uuid, text, uuid, date, date) from public, anon;
grant execute on function public.budget_spent(uuid, text, uuid, date, date) to authenticated;

-- ---------------------------------------------------------------- dashboard
-- Home "remaining budget" = budgets running today in this currency.
do $$
declare
  def text;
  a int;
  b int;
begin
  def := pg_get_functiondef('public.dashboard(text, date, date)'::regprocedure);
  a := position('  select amount into overall_budget from public.budgets' in def);
  b := position('  select jsonb_build_object(' in def);
  if a = 0 or b = 0 or b < a then
    raise exception 'dashboard body not as expected';
  end if;
  def := substr(def, 1, a - 1) || $blk$  -- Budgets running today in this currency (Stage 09).
  select (t->>'allocated')::numeric, (t->>'spent')::numeric
    into budget_limit, budget_spent
    from jsonb_array_elements(public.budgets_overview(current_date)->'totals') t
   where t->>'currency' = p_currency;

$blk$ || substr(def, b);
  execute def;
end $$;
