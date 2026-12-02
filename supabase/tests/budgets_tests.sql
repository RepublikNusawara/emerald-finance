-- Budget tests. One DO block, always rolled back: ends with 'ALL PASSED …' or 'FAIL …'.
do $$
declare
  u uuid := gen_random_uuid(); other uuid := gen_random_uuid();
  acc uuid; acc2 uuid; usd uuid; food uuid; transport uuid;
  b_food uuid; b_all uuid; b_week uuid; b_once uuid;
  m0 date := date_trunc('month', current_date)::date;
  m1 date := (date_trunc('month', current_date) - interval '1 month')::date;
  j jsonb; x jsonb; r record; passed int := 0;
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data, instance_id) values
    (u, 'u_'||u||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Me"}', '00000000-0000-0000-0000-000000000000'),
    (other, 'o_'||other||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Other"}', '00000000-0000-0000-0000-000000000000');
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  set local role authenticated;

  select id into food from public.transaction_categories where user_id is null and kind = 'expense' and slug = 'food';
  select id into transport from public.transaction_categories where user_id is null and kind = 'expense' and slug = 'transport';
  insert into public.accounts (name, type, currency, opening_balance) values ('Wallet', 'cash', 'IDR', 0) returning id into acc;
  insert into public.accounts (name, type, currency, opening_balance) values ('Bank', 'bank', 'IDR', 0) returning id into acc2;
  insert into public.accounts (name, type, currency, opening_balance) values ('Dollar', 'bank', 'USD', 0) returning id into usd;

  -- ============ 1. Period maths
  select * into r from public.budget_period('2026-01-31', null, 'monthly', '2026-02-27');
  if r.period_start <> '2026-01-31' or r.period_end <> '2026-02-27' then raise exception 'FAIL month-end period %', r; end if;
  select * into r from public.budget_period('2026-01-31', null, 'monthly', '2026-03-15');
  if r.period_start <> '2026-02-28' or r.period_end <> '2026-03-30' then raise exception 'FAIL month-end next %', r; end if;
  select * into r from public.budget_period('2026-12-01', null, 'monthly', '2026-12-31');
  if r.period_start <> '2026-12-01' or r.period_end <> '2026-12-31' then raise exception 'FAIL calendar month %', r; end if;
  select * into r from public.budget_period('2026-11-02', null, 'weekly', '2026-11-20');
  if r.period_start <> '2026-11-16' or r.period_end <> '2026-11-22' then raise exception 'FAIL weekly %', r; end if;
  select * into r from public.budget_period('2025-03-01', null, 'yearly', '2026-02-10');
  if r.period_start <> '2025-03-01' or r.period_end <> '2026-02-28' then raise exception 'FAIL yearly %', r; end if;
  select * into r from public.budget_period('2026-12-01', '2026-12-10', 'monthly', '2026-12-05');
  if r.period_end <> '2026-12-10' then raise exception 'FAIL end date caps period %', r; end if;
  if exists (select 1 from public.budget_period('2026-12-01', '2026-12-10', 'none', '2026-12-11')) then raise exception 'FAIL ended budget active'; end if;
  if exists (select 1 from public.budget_period('2026-12-01', null, 'monthly', '2026-11-30')) then raise exception 'FAIL not-started active'; end if;
  begin
    insert into public.budgets (name, amount, currency, recurrence, start_date) values ('x', 10, 'IDR', 'none', m0);
    raise exception 'FAIL one-off without end date';
  exception when others then if sqlerrm not like '%budgets_once_needs_end%' then raise; end if; end;
  passed := passed + 1;

  -- ============ 2. Thresholds; only eligible personal expenses count
  insert into public.budgets (name, category_id, amount, currency, start_date, recurrence)
  values ('Food', food, 1000000, 'IDR', m0, 'monthly') returning id into b_food;

  -- NOT counted: transfer, income, group expense, other currency, other category, outside the period
  insert into public.transactions (type, amount, currency, account_id, transfer_account_id, occurred_on)
    values ('transfer', 5000000, 'IDR', acc, acc2, current_date);
  insert into public.transactions (type, amount, currency, account_id, occurred_on)
    values ('income', 9000000, 'IDR', acc, current_date);
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on, group_id)
    values ('expense', 700000, 'IDR', acc, food, current_date, gen_random_uuid());
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on)
    values ('expense', 50, 'USD', usd, food, current_date);
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on)
    values ('expense', 200000, 'IDR', acc, transport, current_date);
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on)
    values ('expense', 400000, 'IDR', acc, food, m1 + 3);   -- last month

  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on)
    values ('expense', 500000, 'IDR', acc, food, current_date);
  select b into x from jsonb_array_elements(public.budgets_overview()->'budgets') b where (b->>'id')::uuid = b_food;
  if (x->>'spent')::numeric <> 500000 or (x->>'pct')::numeric <> 50 or x->>'alert' is not null then
    raise exception 'FAIL 50%% (ineligible counted?) %', x;
  end if;
  if (x->>'prev_spent')::numeric <> 400000 then raise exception 'FAIL previous period %', x; end if;

  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on)
    values ('expense', 300000, 'IDR', acc, food, current_date);
  select b into x from jsonb_array_elements(public.budgets_overview()->'budgets') b where (b->>'id')::uuid = b_food;
  if x->>'alert' <> 'p80' then raise exception 'FAIL 80%% %', x; end if;
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on)
    values ('expense', 100000, 'IDR', acc, food, current_date);
  select b into x from jsonb_array_elements(public.budgets_overview()->'budgets') b where (b->>'id')::uuid = b_food;
  if x->>'alert' <> 'p90' then raise exception 'FAIL 90%% %', x; end if;
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on)
    values ('expense', 100000, 'IDR', acc, food, current_date);
  select b into x from jsonb_array_elements(public.budgets_overview()->'budgets') b where (b->>'id')::uuid = b_food;
  if x->>'alert' <> 'reached' or (x->>'remaining')::numeric <> 0 then raise exception 'FAIL 100%% %', x; end if;
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on)
    values ('expense', 1, 'IDR', acc, food, current_date);
  select b into x from jsonb_array_elements(public.budgets_overview()->'budgets') b where (b->>'id')::uuid = b_food;
  if x->>'alert' <> 'exceeded' or (x->>'remaining')::numeric <> -1 then raise exception 'FAIL exceeded %', x; end if;
  passed := passed + 1;

  -- ============ 3. Overlapping budgets: allocated adds up, spent counts each expense once
  insert into public.budgets (name, amount, currency, start_date, recurrence)
  values ('Everything', 2000000, 'IDR', m0, 'monthly') returning id into b_all;
  j := public.budgets_overview();
  select t into x from jsonb_array_elements(j->'totals') t where t->>'currency' = 'IDR';
  -- food 1,000,001 + transport 200,000 = 1,200,001 eligible this month
  if (x->>'allocated')::numeric <> 3000000 or (x->>'spent')::numeric <> 1200001
     or (x->>'remaining')::numeric <> 1799999 then
    raise exception 'FAIL totals %', x;
  end if;
  select b into x from jsonb_array_elements(j->'budgets') b where (b->>'id')::uuid = b_all;
  if (x->>'spent')::numeric <> 1200001 then raise exception 'FAIL overall budget %', x; end if;
  -- dashboard uses the same figures
  j := public.dashboard('IDR', m0, current_date);
  if (j->'summary'->>'budget_limit')::numeric <> 3000000 or (j->'summary'->>'budget_spent')::numeric <> 1200001 then
    raise exception 'FAIL dashboard budget %', j->'summary';
  end if;
  passed := passed + 1;

  -- ============ 4. Weekly, one-off and not-yet-started budgets
  insert into public.budgets (name, category_id, amount, currency, start_date, recurrence)
  values ('Rides', transport, 100000, 'IDR', current_date, 'weekly') returning id into b_week;
  insert into public.budgets (name, amount, currency, start_date, end_date, recurrence)
  values ('Trip', 500, 'USD', current_date - 1, current_date + 5, 'none') returning id into b_once;
  insert into public.budgets (name, amount, currency, start_date, recurrence)
  values ('Next year', 100, 'USD', current_date + 400, 'monthly');
  j := public.budgets_overview();
  select b into x from jsonb_array_elements(j->'budgets') b where (b->>'id')::uuid = b_week;
  if (x->>'spent')::numeric <> 200000 or x->>'alert' <> 'exceeded' then raise exception 'FAIL weekly spent %', x; end if;
  select b into x from jsonb_array_elements(j->'budgets') b where (b->>'id')::uuid = b_once;
  if (x->>'spent')::numeric <> 50 or x->>'prev_spent' is not null then raise exception 'FAIL one-off %', x; end if;
  if not exists (select 1 from jsonb_array_elements(j->'budgets') b where b->>'name' = 'Next year' and b->>'state' = 'upcoming') then
    raise exception 'FAIL upcoming state';
  end if;
  select t into x from jsonb_array_elements(j->'totals') t where t->>'currency' = 'USD';
  if (x->>'allocated')::numeric <> 500 then raise exception 'FAIL upcoming budget counted in totals %', x; end if;
  if jsonb_array_length(j->'alerts') <> 2 then raise exception 'FAIL alerts list %', j->'alerts'; end if;
  passed := passed + 1;

  -- ============ 5. Analytics: this month vs last month
  j := public.budget_analytics('IDR');
  if (j->>'this_month')::numeric <> 1200001 or (j->>'last_month')::numeric <> 400000 then
    raise exception 'FAIL analytics totals %', j;
  end if;
  select c into x from jsonb_array_elements(j->'categories') c where c->>'slug' = 'food';
  if (x->>'this_month')::numeric <> 1000001 or (x->>'last_month')::numeric <> 400000 then
    raise exception 'FAIL analytics food %', x;
  end if;
  if jsonb_array_length(j->'months') <> 6
     or (j->'months'->5->>'budget')::numeric <> 2000000
     or (j->'months'->5->>'spent')::numeric <> 1200001 then
    raise exception 'FAIL analytics months %', j->'months';
  end if;
  passed := passed + 1;

  -- ============ 6. Isolation
  perform set_config('request.jwt.claims', json_build_object('sub', other, 'role', 'authenticated')::text, true);
  if (select count(*) from public.budgets) <> 0
     or jsonb_array_length(public.budgets_overview()->'budgets') <> 0 then
    raise exception 'FAIL other user sees budgets';
  end if;
  passed := passed + 1;

  reset role;
  raise exception 'ALL PASSED (% suites)', passed;
end $$;
