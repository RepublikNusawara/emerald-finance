-- Stage 10 — Financial reports & analytics
--
-- One read-only RPC builds a whole report for one currency and date range.
-- Totals use the same rules everywhere in the app:
--   income / expense = personal transactions (group_id is null) of that type;
--   transfers move money between accounts and are never income or expense.

create or replace function public.financial_report(
  p_currency text, p_from date, p_to date, p_bucket text default 'day')
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  len int := p_to - p_from + 1;
  pf date := p_from - (p_to - p_from + 1);   -- previous period of the same length
  pt date := p_from - 1;
  m0 date := date_trunc('month', p_to)::date;
  y0 date := date_trunc('year', p_to)::date;
  step interval;
  result jsonb;
begin
  if uid is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;
  if p_from is null or p_to is null or p_to < p_from then
    raise exception 'Invalid date range' using errcode = '22023';
  end if;
  if len > 3700 then
    raise exception 'Date range too long' using errcode = '22023';
  end if;
  if p_bucket not in ('day', 'week', 'month') then
    raise exception 'Invalid bucket' using errcode = '22023';
  end if;
  step := ('1 ' || p_bucket)::interval;

  with tx as (
    select t.* from public.transactions t
     where t.user_id = uid and t.currency = p_currency and t.group_id is null
  ),
  cur as (select * from tx where occurred_on between p_from and p_to),
  buckets as (
    select b::date as bstart,
           least((b + step)::date - 1, p_to) as bend
      from generate_series(date_trunc(p_bucket, p_from::timestamp), p_to::timestamp, step) b
  ),
  bucket_rows as (
    select greatest(bk.bstart, p_from) as bstart, bk.bend,
           coalesce(sum(c.amount) filter (where c.type = 'income'), 0) as income,
           coalesce(sum(c.amount) filter (where c.type = 'expense'), 0) as expense
      from buckets bk
      left join cur c on c.occurred_on between greatest(bk.bstart, p_from) and bk.bend
     group by bk.bstart, bk.bend
  ),
  sums as (
    select coalesce(sum(amount) filter (where type = 'income'), 0) as income,
           coalesce(sum(amount) filter (where type = 'expense'), 0) as expense,
           count(*) filter (where type in ('income', 'expense')) as n,
           count(*) filter (where type = 'transfer') as transfers
      from cur
  )
  select jsonb_build_object(
    'currency', p_currency,
    'from', p_from,
    'to', p_to,
    'bucket', p_bucket,
    'generated_at', now(),

    'summary', (
      select jsonb_build_object(
        'income', s.income,
        'expense', s.expense,
        'net', s.income - s.expense,
        'savings_rate', case when s.income > 0 then round((s.income - s.expense) * 100 / s.income, 1) end,
        'transactions', s.n,
        'transfers', s.transfers,
        'avg_daily_expense', round(s.expense / len, 2))
      from sums s),

    'expense_by_category', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.total desc)
        from (select c.category_id, cat.slug, cat.name, cat.icon, cat.color_slot,
                     sum(c.amount) as total, count(*) as n
                from cur c left join public.transaction_categories cat on cat.id = c.category_id
               where c.type = 'expense'
               group by c.category_id, cat.slug, cat.name, cat.icon, cat.color_slot) x), '[]'::jsonb),

    'income_by_category', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.total desc)
        from (select c.category_id, cat.slug, cat.name, cat.icon, cat.color_slot,
                     sum(c.amount) as total, count(*) as n
                from cur c left join public.transaction_categories cat on cat.id = c.category_id
               where c.type = 'income'
               group by c.category_id, cat.slug, cat.name, cat.icon, cat.color_slot) x), '[]'::jsonb),

    -- Cash flow per bucket + running total (savings progress).
    'series', coalesce((
      select jsonb_agg(jsonb_build_object(
               'start', r.bstart, 'end', r.bend, 'income', r.income, 'expense', r.expense,
               'net', r.income - r.expense, 'cumulative', r.cum)
             order by r.bstart)
        from (select br.*, sum(br.income - br.expense) over (order by br.bstart) as cum
                from bucket_rows br) r), '[]'::jsonb),

    -- 12 months ending with the report's last month.
    'monthly_trend', (
      select jsonb_agg(jsonb_build_object('month', g.m, 'income', g.income, 'expense', g.expense,
                                          'net', g.income - g.expense) order by g.m)
        from (select gm::date as m,
                     coalesce(sum(t.amount) filter (where t.type = 'income'), 0) as income,
                     coalesce(sum(t.amount) filter (where t.type = 'expense'), 0) as expense
                from generate_series(m0 - interval '11 months', m0, interval '1 month') gm
                left join tx t on t.occurred_on >= gm::date and t.occurred_on < (gm + interval '1 month')::date
               group by gm) g),

    -- Top expense categories month by month (last 6 months), for trends.
    'category_trends', coalesce((
      select jsonb_agg(jsonb_build_object('category_id', top.category_id, 'slug', top.slug, 'name', top.name,
                                          'color_slot', top.color_slot,
                                          'months', (
               select jsonb_agg(jsonb_build_object('month', gm::date, 'total', coalesce((
                        select sum(t.amount) from tx t
                         where t.type = 'expense' and t.category_id is not distinct from top.category_id
                           and t.occurred_on >= gm::date and t.occurred_on < (gm + interval '1 month')::date), 0))
                      order by gm)
                 from generate_series(m0 - interval '5 months', m0, interval '1 month') gm))
             order by top.total desc)
        from (select t.category_id, cat.slug, cat.name, cat.color_slot, sum(t.amount) as total
                from tx t left join public.transaction_categories cat on cat.id = t.category_id
               where t.type = 'expense' and t.occurred_on >= (m0 - interval '5 months')::date
                 and t.occurred_on <= p_to
               group by t.category_id, cat.slug, cat.name, cat.color_slot
               order by sum(t.amount) desc
               limit 5) top), '[]'::jsonb),

    'comparisons', jsonb_build_object(
      'previous_period', (
        select jsonb_build_object('from', pf, 'to', pt,
                 'income', coalesce(sum(amount) filter (where type = 'income'), 0),
                 'expense', coalesce(sum(amount) filter (where type = 'expense'), 0))
          from tx where occurred_on between pf and pt),
      'month', (
        select jsonb_build_object('month', m0,
                 'income', coalesce(sum(amount) filter (where type = 'income' and occurred_on >= m0), 0),
                 'expense', coalesce(sum(amount) filter (where type = 'expense' and occurred_on >= m0), 0),
                 'prev_income', coalesce(sum(amount) filter (where type = 'income' and occurred_on < m0), 0),
                 'prev_expense', coalesce(sum(amount) filter (where type = 'expense' and occurred_on < m0), 0))
          from tx where occurred_on >= (m0 - interval '1 month')::date
                    and occurred_on < (m0 + interval '1 month')::date),
      'year', (
        select jsonb_build_object('year', extract(year from y0)::int,
                 'income', coalesce(sum(amount) filter (where type = 'income' and occurred_on >= y0), 0),
                 'expense', coalesce(sum(amount) filter (where type = 'expense' and occurred_on >= y0), 0),
                 'prev_income', coalesce(sum(amount) filter (where type = 'income' and occurred_on < y0), 0),
                 'prev_expense', coalesce(sum(amount) filter (where type = 'expense' and occurred_on < y0), 0))
          from tx where occurred_on >= (y0 - interval '1 year')::date
                    and occurred_on < (y0 + interval '1 year')::date)
    ),

    -- Current balances (not limited to the date range).
    'accounts', coalesce((
      select jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name, 'type', a.type, 'balance', ab.balance)
             order by ab.balance desc)
        from public.accounts a join public.account_balances ab on ab.account_id = a.id
       where a.user_id = uid and a.currency = p_currency and not a.is_archived), '[]'::jsonb),

    -- Net worth = account balances + money owed to me − money I owe (personal debts).
    'net_worth', (
      select jsonb_build_object(
               'accounts', coalesce((select sum(ab.balance) from public.account_balances ab
                                      join public.accounts a on a.id = ab.account_id
                                     where a.user_id = uid and a.currency = p_currency and not a.is_archived), 0),
               'owed_to_me', coalesce((select sum(outstanding) from public.debt_balances
                                        where user_id = uid and currency = p_currency and direction = 'owed_to_me'), 0),
               'i_owe', coalesce((select sum(outstanding) from public.debt_balances
                                   where user_id = uid and currency = p_currency and direction = 'i_owe'), 0))),

    -- Budgets running on the report's last day.
    'budgets', coalesce((
      select jsonb_agg(b order by (b->>'pct')::numeric desc nulls last)
        from jsonb_array_elements(public.budgets_overview(least(p_to, current_date))->'budgets') b
       where b->>'currency' = p_currency and b->>'state' = 'active'), '[]'::jsonb)
  ) into result;

  -- Net worth total.
  result := jsonb_set(result, '{net_worth,total}', to_jsonb(
    (result->'net_worth'->>'accounts')::numeric
    + (result->'net_worth'->>'owed_to_me')::numeric
    - (result->'net_worth'->>'i_owe')::numeric));
  return result;
end;
$$;

revoke execute on function public.financial_report(text, date, date, text) from public, anon;
grant execute on function public.financial_report(text, date, date, text) to authenticated;

-- Currencies the user has data in (for the report currency filter).
create or replace function public.report_currencies()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(c order by c), '[]'::jsonb) from (
    select distinct currency as c from public.accounts where user_id = auth.uid()
    union select distinct currency from public.transactions where user_id = auth.uid()
  ) x
$$;
revoke execute on function public.report_currencies() from public, anon;
grant execute on function public.report_currencies() to authenticated;
