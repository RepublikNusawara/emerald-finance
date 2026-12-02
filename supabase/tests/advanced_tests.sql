-- Stage 11 tests: FX conversion, subscriptions, savings goals, calendar.
-- One DO block, always rolled back.
do $$
declare
  u uuid := gen_random_uuid(); other uuid := gen_random_uuid();
  acc uuid; usd uuid; r record; j jsonb; g uuid; t uuid; sub uuid; passed int := 0; v numeric;
  d0 date := current_date - 10;
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data, instance_id) values
    (u, 'u_'||u||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Me"}', '00000000-0000-0000-0000-000000000000'),
    (other, 'o_'||other||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Other"}', '00000000-0000-0000-0000-000000000000');
  -- market rates (as the sync function would store them): 1 EUR = …
  insert into public.exchange_rates (base, quote, rate, rate_date, source) values
    ('EUR', 'USD', 1.10, d0, 'ecb'), ('EUR', 'IDR', 17600, d0, 'ecb'), ('EUR', 'AUD', 1.65, d0, 'ecb'),
    ('EUR', 'USD', 1.20, current_date - 1, 'ecb'), ('EUR', 'IDR', 18000, current_date - 1, 'ecb'),
    ('EUR', 'AUD', 1.60, current_date - 1, 'ecb');

  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  set local role authenticated;

  -- ============ 1. FX: direct, inverse, cross, historical, manual precedence
  select * into r from public.fx_rate_info('EUR', 'USD', current_date);
  if r.rate <> 1.20 or r.source <> 'ecb' then raise exception 'FAIL EUR->USD %', r; end if;
  select * into r from public.fx_rate_info('USD', 'EUR', current_date);
  if round(r.rate, 6) <> round(1 / 1.20, 6) then raise exception 'FAIL USD->EUR %', r; end if;
  select * into r from public.fx_rate_info('USD', 'IDR', current_date);
  if r.rate <> 15000 then raise exception 'FAIL cross USD->IDR %', r; end if;
  select * into r from public.fx_rate_info('USD', 'IDR', d0 + 2);          -- historical
  if r.rate <> 16000 or r.rate_date <> d0 then raise exception 'FAIL historical %', r; end if;
  if exists (select 1 from public.fx_rate_info('USD', 'IDR', d0 - 1)) then raise exception 'FAIL no rate before history'; end if;
  if public.convert_amount(12.34, 'USD', 'IDR', current_date) <> 185100 then raise exception 'FAIL convert to 0-decimal'; end if;
  if public.convert_amount(100000, 'IDR', 'AUD', current_date) <> 8.89 then
    raise exception 'FAIL convert IDR->AUD %', public.convert_amount(100000, 'IDR', 'AUD', current_date);
  end if;
  insert into public.exchange_rates (user_id, base, quote, rate, rate_date, source)
  values (u, 'USD', 'IDR', 15500, current_date - 1, 'manual');
  select * into r from public.fx_rate_info('USD', 'IDR', current_date);
  if r.rate <> 15500 or r.source <> 'manual' then raise exception 'FAIL manual wins same date %', r; end if;
  select * into r from public.fx_rate_info('IDR', 'USD', current_date);
  if r.source <> 'manual' then raise exception 'FAIL manual inverse %', r; end if;
  begin
    insert into public.exchange_rates (base, quote, rate, rate_date, source) values ('EUR', 'JPY', 160, current_date, 'ecb');
    raise exception 'FAIL user wrote market rate';
  exception when others then if sqlerrm like 'FAIL%' then raise; end if; end;
  j := public.fx_history('USD', 'IDR', d0 - 5, current_date);
  if jsonb_array_length(j) <> 2 then raise exception 'FAIL history %', j; end if;
  passed := passed + 1;

  -- ============ 2. Original amounts untouched; net worth in base currency
  insert into public.accounts (name, type, currency, opening_balance) values ('Wallet', 'cash', 'IDR', 1550000) returning id into acc;
  insert into public.accounts (name, type, currency, opening_balance) values ('Dollar', 'bank', 'USD', 100) returning id into usd;
  insert into public.transactions (type, amount, currency, account_id, occurred_on)
    values ('expense', 10, 'USD', usd, current_date) returning id into t;
  j := public.net_worth_in('IDR');
  -- 1,550,000 IDR + 90 USD × 15,500 (manual) = 2,945,000
  if (j->>'total')::numeric <> 2945000 then raise exception 'FAIL net worth in IDR %', j; end if;
  if (select amount from public.transactions where id = t) <> 10 or (select currency from public.transactions where id = t) <> 'USD' then
    raise exception 'FAIL original amount changed';
  end if;
  j := public.net_worth_in('GBP');
  if jsonb_array_length(j->'missing') <> 2 then raise exception 'FAIL missing rates reported %', j; end if;
  passed := passed + 1;

  -- ============ 3. Subscriptions
  insert into public.recurring_transactions (type, account_id, amount, merchant, frequency, start_date, is_subscription, subscription_kind)
    values ('expense', usd, 15.49, 'Netflix', 'monthly', current_date + 3, true, 'streaming') returning id into sub;
  insert into public.recurring_transactions (type, account_id, amount, merchant, frequency, start_date, is_subscription, subscription_kind)
    values ('expense', usd, 120, 'Cloud', 'yearly', current_date + 30, true, 'software');
  insert into public.recurring_transactions (type, account_id, amount, merchant, frequency, start_date)
    values ('expense', acc, 50000, 'Gym', 'weekly', current_date + 1);
  insert into public.recurring_transactions (type, account_id, amount, description, frequency, start_date)
    values ('income', acc, 9000000, 'Salary', 'monthly', current_date + 5);
  j := public.subscriptions_overview();
  if jsonb_array_length(j->'subscriptions') <> 2
     or (j->'subscriptions'->0->>'name') <> 'Netflix'
     or (j->'subscriptions'->0->>'next_payment')::date <> current_date + 3 then
    raise exception 'FAIL subscriptions %', j->'subscriptions';
  end if;
  if (select (x->>'monthly')::numeric from jsonb_array_elements(j->'totals') x where x->>'currency' = 'USD') <> 25.49 then
    raise exception 'FAIL monthly total %', j->'totals';
  end if;
  if jsonb_array_length(j->'candidates') <> 1 or j->'candidates'->0->>'name' <> 'Gym' then
    raise exception 'FAIL candidates %', j->'candidates';
  end if;
  passed := passed + 1;

  -- ============ 4. Savings goals
  insert into public.savings_goals (name, target_amount, currency, target_date) values ('Laptop', 20000000, 'IDR', current_date + 200) returning id into g;
  insert into public.goal_contributions (goal_id, amount, contributed_on) values (g, 5000000, current_date - 30), (g, 3000000, current_date);
  insert into public.goal_contributions (goal_id, amount) values (g, -1000000);
  select * into r from public.savings_goal_balances where id = g;
  if r.saved <> 7000000 or r.pct <> 35.0 or r.remaining <> 13000000 or r.contribution_count <> 3 or r.monthly_needed is null then
    raise exception 'FAIL goal balance %', r;
  end if;
  begin
    insert into public.goal_contributions (goal_id, amount) values (g, -7000001);
    raise exception 'FAIL over-withdrawal';
  exception when others then if sqlerrm not like 'Withdrawal exceeds%' then raise; end if; end;
  insert into public.goal_contributions (goal_id, amount) values (g, -6000000);   -- balance now 1,000,000
  begin
    delete from public.goal_contributions where goal_id = g and amount = 5000000;  -- would leave −4,000,000
    raise exception 'FAIL negative after delete';
  exception when others then if sqlerrm not like 'Removing this would make%' then raise; end if; end;
  passed := passed + 1;

  -- ============ 5. Calendar
  insert into public.debts (direction, counterparty, amount, currency, due_date) values ('i_owe', 'Sari', 200000, 'IDR', current_date + 7);
  j := public.financial_calendar(current_date, current_date + 35);
  if not exists (select 1 from jsonb_array_elements(j) e where e->>'kind' = 'subscription' and e->>'title' = 'Netflix' and (e->>'date')::date = current_date + 3)
     or not exists (select 1 from jsonb_array_elements(j) e where e->>'kind' = 'income' and (e->>'date')::date = current_date + 5)
     or not exists (select 1 from jsonb_array_elements(j) e where e->>'kind' = 'debt' and (e->>'date')::date = current_date + 7)
     or (select count(*) from jsonb_array_elements(j) e where e->>'title' = 'Gym') <> 5 then
    raise exception 'FAIL calendar %', j;
  end if;
  passed := passed + 1;

  -- ============ 6. Isolation
  perform set_config('request.jwt.claims', json_build_object('sub', other, 'role', 'authenticated')::text, true);
  if (select count(*) from public.exchange_rates where source = 'manual') <> 0
     or (select count(*) from public.savings_goals) <> 0
     or jsonb_array_length(public.subscriptions_overview()->'subscriptions') <> 0
     or jsonb_array_length(public.financial_calendar(current_date, current_date + 35)) <> 0 then
    raise exception 'FAIL other user sees data';
  end if;
  select * into r from public.fx_rate_info('USD', 'IDR', current_date);
  if r.source <> 'ecb' then raise exception 'FAIL other user got my manual rate'; end if;
  passed := passed + 1;

  reset role;
  raise exception 'ALL PASSED (% suites)', passed;
end $$;
