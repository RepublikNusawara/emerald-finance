-- Personal debt & lending tests. One DO block, always rolled back:
-- ends with 'ALL PASSED …' or 'FAIL …'.
do $$
declare
  u uuid := gen_random_uuid(); other uuid := gen_random_uuid();
  acc uuid; acc_usd uuid; d1 uuid; d2 uuid; d3 uuid; p1 uuid;
  n int; passed int := 0; j jsonb;
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data, instance_id) values
    (u, 'u_'||u||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Me"}', '00000000-0000-0000-0000-000000000000'),
    (other, 'o_'||other||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Other"}', '00000000-0000-0000-0000-000000000000');
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  set local role authenticated;

  insert into public.accounts (name, type, currency, opening_balance)
  values ('Wallet', 'cash', 'IDR', 1000000) returning id into acc;
  insert into public.accounts (name, type, currency, opening_balance)
  values ('Dollar', 'bank', 'USD', 0) returning id into acc_usd;

  -- ============ 1. Lending from an account: balance moves, never income/expense
  insert into public.debts (direction, counterparty, amount, currency, borrowed_on, due_date, account_id, contact)
  values ('owed_to_me', 'Budi', 300000, 'IDR', current_date - 10, current_date + 5, acc, 'budi@mail.com')
  returning id into d1;
  if (select balance from public.account_balances where account_id = acc) <> 700000 then raise exception 'FAIL lend balance'; end if;
  j := public.dashboard('IDR', current_date - 30, current_date);
  if (j->'summary'->>'income')::numeric <> 0 or (j->'summary'->>'expense')::numeric <> 0 then
    raise exception 'FAIL lending counted as income/expense';
  end if;
  if (j->'summary'->>'owed_to_me')::numeric <> 300000 then raise exception 'FAIL dashboard owed_to_me %', j->'summary'; end if;
  if (select status from public.debt_balances where id = d1) <> 'pending' then raise exception 'FAIL status pending'; end if;
  -- due in 5 days, reminder 3 days before → not yet; 7 days before → yes
  if (select reminder_due from public.debt_balances where id = d1) then raise exception 'FAIL reminder too early'; end if;
  update public.debts set remind_days_before = 7 where id = d1;
  if not (select reminder_due from public.debt_balances where id = d1) then raise exception 'FAIL reminder missing'; end if;
  passed := passed + 1;

  -- ============ 2. Multiple installments (partial) then full; outstanding & status
  insert into public.debt_payments (debt_id, amount, paid_on, account_id) values (d1, 100000, current_date - 5, acc);
  if (select status from public.debt_balances where id = d1) <> 'partial'
     or (select outstanding from public.debt_balances where id = d1) <> 200000 then
    raise exception 'FAIL partial';
  end if;
  insert into public.debt_payments (debt_id, amount, paid_on) values (d1, 50000, current_date - 2) returning id into p1;  -- cash, no account
  if (select outstanding from public.debt_balances where id = d1) <> 150000
     or (select payment_count from public.debt_balances where id = d1) <> 2 then
    raise exception 'FAIL second installment';
  end if;
  -- over-payment blocked
  begin
    insert into public.debt_payments (debt_id, amount) values (d1, 150001);
    raise exception 'FAIL overpay allowed';
  exception when others then if sqlerrm not like 'Payment exceeds%' then raise; end if; end;
  -- editing an installment above the remainder blocked
  begin
    update public.debt_payments set amount = 200001 where id = p1;
    raise exception 'FAIL overpay by edit';
  exception when others then if sqlerrm not like 'Payment exceeds%' then raise; end if; end;
  insert into public.debt_payments (debt_id, amount, account_id) values (d1, 150000, acc);
  if (select status from public.debt_balances where id = d1) <> 'paid'
     or (select outstanding from public.debt_balances where id = d1) <> 0
     or not (select is_settled from public.debts where id = d1) then
    raise exception 'FAIL full payment';
  end if;
  -- 1,000,000 − 300,000 lent + 100,000 + 150,000 received into the wallet (50,000 was cash elsewhere)
  if (select balance from public.account_balances where account_id = acc) <> 950000 then
    raise exception 'FAIL account after repayments %', (select balance from public.account_balances where account_id = acc);
  end if;
  -- cannot shrink the debt below what was already repaid
  begin
    update public.debts set amount = 100000 where id = d1;
    raise exception 'FAIL shrink below paid';
  exception when others then if sqlerrm not like 'Amount cannot be less%' then raise; end if; end;
  -- deleting an installment reopens the debt
  delete from public.debt_payments where id = p1;
  if (select status from public.debt_balances where id = d1) <> 'partial' or (select is_settled from public.debts where id = d1) then
    raise exception 'FAIL reopen after delete';
  end if;
  passed := passed + 1;

  -- ============ 3. Borrowing (I owe), overdue status, decimals, currency rules
  insert into public.debts (direction, counterparty, amount, currency, borrowed_on, due_date, account_id)
  values ('i_owe', 'Sari', 120.50, 'USD', current_date - 40, current_date - 1, acc_usd) returning id into d2;
  if (select balance from public.account_balances where account_id = acc_usd) <> 120.50 then raise exception 'FAIL borrow balance'; end if;
  if (select status from public.debt_balances where id = d2) <> 'overdue' then raise exception 'FAIL overdue'; end if;
  insert into public.debt_payments (debt_id, amount, account_id) values (d2, 20.25, acc_usd);
  if (select status from public.debt_balances where id = d2) <> 'overdue'
     or (select outstanding from public.debt_balances where id = d2) <> 100.25 then
    raise exception 'FAIL overdue partial';
  end if;
  if (select balance from public.account_balances where account_id = acc_usd) <> 100.25 then raise exception 'FAIL repay balance'; end if;
  begin
    insert into public.debt_payments (debt_id, amount) values (d2, 0.001);
    raise exception 'FAIL sub-cent';
  exception when others then if sqlerrm not like 'Invalid amount%' and sqlerrm not like '%amount_check%' then raise; end if; end;
  begin
    insert into public.debt_payments (debt_id, amount, account_id) values (d2, 10, acc);  -- IDR account for USD debt
    raise exception 'FAIL currency mismatch';
  exception when others then if sqlerrm not like 'Account currency must match%' then raise; end if; end;
  begin
    insert into public.debts (direction, counterparty, amount, currency, borrowed_on, due_date)
    values ('i_owe', 'X', 10, 'USD', current_date, current_date - 1);
    raise exception 'FAIL due before start';
  exception when others then if sqlerrm not like '%debts_due_after_start%' then raise; end if; end;
  begin
    update public.debts set direction = 'owed_to_me' where id = d2;
    raise exception 'FAIL direction change';
  exception when others then if sqlerrm not like 'Direction cannot change%' then raise; end if; end;
  passed := passed + 1;

  -- ============ 4. Overview totals per currency, dashboard upcoming uses outstanding
  insert into public.debts (direction, counterparty, amount, currency, due_date)
  values ('owed_to_me', 'Rina', 75000, 'IDR', current_date + 3) returning id into d3;
  j := public.debts_overview();
  if (select (t->>'owed_to_me')::numeric from jsonb_array_elements(j->'totals') t where t->>'currency' = 'IDR') <> 75000 + 50000
     or (select (t->>'i_owe')::numeric from jsonb_array_elements(j->'totals') t where t->>'currency' = 'USD') <> 100.25
     or (j->>'overdue_count')::int <> 1 or (j->>'open_count')::int <> 3 then
    raise exception 'FAIL overview %', j;
  end if;
  j := public.dashboard('IDR', current_date - 30, current_date);
  if not exists (select 1 from jsonb_array_elements(j->'upcoming') x
                  where x->>'kind' = 'debt' and (x->>'id')::uuid = d1 and (x->>'amount')::numeric = 50000) then
    raise exception 'FAIL dashboard upcoming %', j->'upcoming';
  end if;
  passed := passed + 1;

  -- ============ 5. Isolation
  perform set_config('request.jwt.claims', json_build_object('sub', other, 'role', 'authenticated')::text, true);
  n := (select count(*) from public.debts) + (select count(*) from public.debt_payments)
     + (select count(*) from public.debt_balances) + (select count(*) from public.debt_movements);
  if n <> 0 then raise exception 'FAIL other user sees % rows', n; end if;
  begin
    insert into public.debt_payments (debt_id, amount) values (d2, 1);
    raise exception 'FAIL pay someone else''s debt';
  exception when others then if sqlerrm not like 'Debt not found%' then raise; end if; end;
  passed := passed + 1;

  reset role;
  raise exception 'ALL PASSED (% suites)', passed;
end $$;
