-- Core tests (stages 2–5): profiles, accounts, transactions, transfers,
-- decimals, idempotency, recurring, dashboard, isolation. Always rolled back.
do $$
declare
  u uuid := gen_random_uuid(); other uuid := gen_random_uuid();
  wallet uuid; bank uuid; usd uuid; arch uuid; food uuid; salary uuid; rec uuid; ref uuid := gen_random_uuid();
  t1 uuid; j jsonb; n int; passed int := 0; b numeric;
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data, instance_id) values
    (u, 'u_'||u||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Core User","language":"id"}', '00000000-0000-0000-0000-000000000000'),
    (other, 'o_'||other||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Other"}', '00000000-0000-0000-0000-000000000000');

  -- ============ 1. Profile created on sign-up, isolated
  if (select full_name from public.profiles where id = u) <> 'Core User' then raise exception 'FAIL profile on signup'; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  set local role authenticated;
  if (select count(*) from public.profiles) <> 1 then raise exception 'FAIL sees other profiles'; end if;
  update public.profiles set full_name = 'Renamed' where id = other;   -- RLS: no effect
  update public.profiles set full_name = 'Renamed' where id = u;
  if (select full_name from public.profiles where id = u) <> 'Renamed' then raise exception 'FAIL own profile update'; end if;
  passed := passed + 1;

  -- ============ 2. Accounts, income/expense, balances, decimals
  select id into food from public.transaction_categories where user_id is null and kind = 'expense' and slug = 'food';
  select id into salary from public.transaction_categories where user_id is null and kind = 'income' order by sort_order limit 1;
  insert into public.accounts (name, type, currency, opening_balance) values ('Wallet', 'cash', 'IDR', 500000) returning id into wallet;
  insert into public.accounts (name, type, currency, opening_balance) values ('Bank', 'bank', 'IDR', 0) returning id into bank;
  insert into public.accounts (name, type, currency, opening_balance) values ('USD', 'bank', 'USD', 0) returning id into usd;
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on) values
    ('income', 1000000, 'IDR', bank, salary, current_date),
    ('expense', 125000, 'IDR', wallet, food, current_date);
  if (select balance from public.account_balances where account_id = wallet) <> 375000
     or (select balance from public.account_balances where account_id = bank) <> 1000000 then
    raise exception 'FAIL balances after income/expense';
  end if;
  insert into public.transactions (type, amount, currency, account_id, occurred_on) values
    ('income', 0.10, 'USD', usd, current_date), ('income', 0.20, 'USD', usd, current_date);
  if (select balance from public.account_balances where account_id = usd) <> 0.30 then raise exception 'FAIL decimal 0.1+0.2'; end if;
  begin
    insert into public.transactions (type, amount, currency, account_id, occurred_on) values ('expense', 0, 'USD', usd, current_date);
    raise exception 'FAIL zero amount';
  exception when others then if sqlerrm like 'FAIL%' then raise; end if; end;
  -- currency always follows the account
  insert into public.transactions (type, amount, currency, account_id, occurred_on) values ('expense', 1, 'EUR', usd, current_date) returning id into t1;
  if (select currency from public.transactions where id = t1) <> 'USD' then raise exception 'FAIL currency forced to account'; end if;
  delete from public.transactions where id = t1;
  passed := passed + 1;

  -- ============ 3. Transfers: move money, never income/expense, rules
  insert into public.transactions (type, amount, currency, account_id, transfer_account_id, occurred_on, client_ref)
    values ('transfer', 200000, 'IDR', bank, wallet, current_date, ref);
  begin
    insert into public.transactions (type, amount, currency, account_id, transfer_account_id, occurred_on, client_ref)
      values ('transfer', 200000, 'IDR', bank, wallet, current_date, ref);
    raise exception 'FAIL duplicate transfer';
  exception when unique_violation then null; end;
  if (select balance from public.account_balances where account_id = wallet) <> 575000
     or (select balance from public.account_balances where account_id = bank) <> 800000 then
    raise exception 'FAIL transfer balances';
  end if;
  j := public.dashboard('IDR', date_trunc('month', current_date)::date, current_date);
  if (j->'summary'->>'income')::numeric <> 1000000 or (j->'summary'->>'expense')::numeric <> 125000 then
    raise exception 'FAIL transfer counted in dashboard %', j->'summary';
  end if;
  begin
    insert into public.transactions (type, amount, currency, account_id, transfer_account_id, occurred_on)
      values ('transfer', 100, 'IDR', bank, usd, current_date);
    raise exception 'FAIL cross-currency without rate';
  exception when others then if sqlerrm not like 'Exchange rate is required%' then raise; end if; end;
  insert into public.transactions (type, amount, currency, account_id, transfer_account_id, occurred_on, exchange_rate)
    values ('transfer', 155000, 'IDR', bank, usd, current_date, 0.0000645) returning id into t1;
  if (select transfer_amount from public.transactions where id = t1) <> 10.00 then
    raise exception 'FAIL computed transfer amount %', (select transfer_amount from public.transactions where id = t1);
  end if;
  if (select balance from public.account_balances where account_id = usd) <> 10.30 then raise exception 'FAIL cross transfer in'; end if;
  insert into public.accounts (name, type, currency, opening_balance, is_archived) values ('Old', 'cash', 'IDR', 0, true) returning id into arch;
  begin
    insert into public.transactions (type, amount, currency, account_id, occurred_on) values ('expense', 1, 'IDR', arch, current_date);
    raise exception 'FAIL archived account used';
  exception when others then if sqlerrm not like 'Account is archived%' then raise; end if; end;
  passed := passed + 1;

  -- ============ 4. Recurring: posts due occurrences once, month-end safe
  insert into public.recurring_transactions (type, account_id, amount, description, frequency, start_date)
    values ('expense', wallet, 50000, 'Rent share', 'monthly', current_date - 62) returning id into rec;
  perform public.process_my_recurring();
  n := (select count(*) from public.transactions where recurring_id = rec);
  perform public.process_my_recurring();
  if n < 2 or (select count(*) from public.transactions where recurring_id = rec) <> n then
    raise exception 'FAIL recurring postings % / duplicates', n;
  end if;
  if (select next_run_date from public.recurring_transactions where id = rec) <= current_date then
    raise exception 'FAIL next run not advanced';
  end if;
  if public.recurring_occurrence('2026-01-31', 'monthly', 1) <> '2026-02-28' then raise exception 'FAIL month-end'; end if;
  passed := passed + 1;

  -- ============ 5. Isolation of every personal table
  perform set_config('request.jwt.claims', json_build_object('sub', other, 'role', 'authenticated')::text, true);
  n := (select count(*) from public.accounts) + (select count(*) from public.transactions)
     + (select count(*) from public.recurring_transactions) + (select count(*) from public.account_balances);
  if n <> 0 then raise exception 'FAIL other user sees % rows', n; end if;
  begin
    insert into public.transactions (type, amount, currency, account_id, occurred_on) values ('expense', 1, 'IDR', wallet, current_date);
    raise exception 'FAIL wrote into another user''s account';
  exception when others then if sqlerrm like 'FAIL%' then raise; end if; end;
  update public.accounts set opening_balance = 0 where id = wallet;
  delete from public.transactions where user_id = u;
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  if (select count(*) from public.transactions) = 0 or (select opening_balance from public.accounts where id = wallet) <> 500000 then
    raise exception 'FAIL other user modified data';
  end if;
  passed := passed + 1;

  reset role;
  raise exception 'ALL PASSED (% suites)', passed;
end $$;
