-- Report tests: every report total must equal a direct sum over the
-- database rows. One DO block, always rolled back.
do $$
declare
  u uuid := gen_random_uuid(); other uuid := gen_random_uuid();
  acc uuid; acc2 uuid; food uuid; salary uuid;
  m0 date := date_trunc('month', current_date)::date;
  m1 date := (date_trunc('month', current_date) - interval '1 month')::date;
  y1 date := (date_trunc('year', current_date) - interval '1 year')::date;
  j jsonb; raw_in numeric; raw_out numeric; passed int := 0; b text;
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data, instance_id) values
    (u, 'u_'||u||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Me"}', '00000000-0000-0000-0000-000000000000'),
    (other, 'o_'||other||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Other"}', '00000000-0000-0000-0000-000000000000');
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  set local role authenticated;

  select id into food from public.transaction_categories where user_id is null and kind = 'expense' and slug = 'food';
  select id into salary from public.transaction_categories where user_id is null and kind = 'income' order by sort_order limit 1;
  insert into public.accounts (name, type, currency, opening_balance) values ('Wallet', 'cash', 'IDR', 100000) returning id into acc;
  insert into public.accounts (name, type, currency, opening_balance) values ('Bank', 'bank', 'IDR', 0) returning id into acc2;

  -- this month
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on) values
    ('income', 10000000, 'IDR', acc2, salary, m0),
    ('expense', 1250000, 'IDR', acc, food, m0),
    ('expense', 750000, 'IDR', acc2, null, current_date);
  -- noise that must never count
  insert into public.transactions (type, amount, currency, account_id, transfer_account_id, occurred_on)
    values ('transfer', 3000000, 'IDR', acc2, acc, current_date);
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on, group_id)
    values ('expense', 999999, 'IDR', acc, food, current_date, gen_random_uuid());
  -- last month & last year
  insert into public.transactions (type, amount, currency, account_id, category_id, occurred_on) values
    ('income', 8000000, 'IDR', acc2, salary, m1),
    ('expense', 4000000, 'IDR', acc, food, m1 + 1),
    ('expense', 123456, 'IDR', acc, food, y1 + 40);
  -- a debt: owed to me 500,000 (record only)
  insert into public.debts (direction, counterparty, amount, currency) values ('owed_to_me', 'Budi', 500000, 'IDR');

  -- ============ 1. Monthly report totals = raw sums
  j := public.financial_report('IDR', m0, (m0 + interval '1 month')::date - 1, 'day');
  select coalesce(sum(amount) filter (where type = 'income'), 0), coalesce(sum(amount) filter (where type = 'expense'), 0)
    into raw_in, raw_out
    from public.transactions where currency = 'IDR' and group_id is null
     and occurred_on between m0 and (m0 + interval '1 month')::date - 1;
  if (j->'summary'->>'income')::numeric <> raw_in or (j->'summary'->>'expense')::numeric <> raw_out then
    raise exception 'FAIL month totals % vs %/%', j->'summary', raw_in, raw_out;
  end if;
  if raw_in <> 10000000 or raw_out <> 2000000 then raise exception 'FAIL fixture (transfer/group leaked?) %/%', raw_in, raw_out; end if;
  if (j->'summary'->>'net')::numeric <> 8000000 or (j->'summary'->>'savings_rate')::numeric <> 80.0
     or (j->'summary'->>'transfers')::int <> 1 or (j->'summary'->>'transactions')::int <> 3 then
    raise exception 'FAIL summary %', j->'summary';
  end if;
  -- distributions add up to the totals
  if (select sum((x->>'total')::numeric) from jsonb_array_elements(j->'expense_by_category') x) <> raw_out
     or (select sum((x->>'total')::numeric) from jsonb_array_elements(j->'income_by_category') x) <> raw_in then
    raise exception 'FAIL distributions';
  end if;
  -- buckets add up, cumulative ends at net
  if (select sum((x->>'income')::numeric) from jsonb_array_elements(j->'series') x) <> raw_in
     or (select sum((x->>'expense')::numeric) from jsonb_array_elements(j->'series') x) <> raw_out
     or (j->'series'->-1->>'cumulative')::numeric <> 8000000
     or jsonb_array_length(j->'series') <> extract(day from (m0 + interval '1 month - 1 day'))::int then
    raise exception 'FAIL series';
  end if;
  passed := passed + 1;

  -- ============ 2. Weekly / annual buckets and custom ranges
  foreach b in array array['week', 'month'] loop
    j := public.financial_report('IDR', y1, current_date, b);
    select coalesce(sum(amount) filter (where type = 'expense'), 0) into raw_out
      from public.transactions where currency = 'IDR' and group_id is null and occurred_on between y1 and current_date;
    if (select sum((x->>'expense')::numeric) from jsonb_array_elements(j->'series') x) <> raw_out
       or (j->'summary'->>'expense')::numeric <> raw_out then
      raise exception 'FAIL % buckets', b;
    end if;
    if (j->'series'->0->>'start')::date <> y1 then raise exception 'FAIL first bucket clamped %', j->'series'->0; end if;
  end loop;
  j := public.financial_report('IDR', current_date, current_date, 'day');  -- daily
  if jsonb_array_length(j->'series') <> 1 then raise exception 'FAIL daily series'; end if;
  begin
    perform public.financial_report('IDR', current_date, current_date - 1, 'day');
    raise exception 'FAIL reversed range';
  exception when others then if sqlerrm not like 'Invalid date range%' then raise; end if; end;
  passed := passed + 1;

  -- ============ 3. Comparisons
  j := public.financial_report('IDR', m0, current_date, 'day');
  if (j->'comparisons'->'month'->>'expense')::numeric <> 2000000
     or (j->'comparisons'->'month'->>'prev_expense')::numeric <> 4000000
     or (j->'comparisons'->'month'->>'prev_income')::numeric <> 8000000 then
    raise exception 'FAIL month comparison %', j->'comparisons'->'month';
  end if;
  select coalesce(sum(amount) filter (where type = 'expense' and occurred_on >= date_trunc('year', current_date)), 0),
         coalesce(sum(amount) filter (where type = 'expense' and occurred_on < date_trunc('year', current_date)), 0)
    into raw_in, raw_out
    from public.transactions where currency = 'IDR' and group_id is null
     and occurred_on >= y1 and occurred_on < date_trunc('year', current_date) + interval '1 year';
  if (j->'comparisons'->'year'->>'expense')::numeric <> raw_in
     or (j->'comparisons'->'year'->>'prev_expense')::numeric <> raw_out then
    raise exception 'FAIL year comparison %', j->'comparisons'->'year';
  end if;
  if jsonb_array_length(j->'monthly_trend') <> 12
     or (j->'monthly_trend'->-1->>'expense')::numeric <> 2000000 then
    raise exception 'FAIL monthly trend';
  end if;
  if (select (x->>'slug') from jsonb_array_elements(j->'category_trends') x limit 1) <> 'food' then
    raise exception 'FAIL category trends %', j->'category_trends';
  end if;
  passed := passed + 1;

  -- ============ 4. Balances & net worth match account_balances + debts
  if (j->'net_worth'->>'accounts')::numeric <> (select sum(balance) from public.account_balances where currency = 'IDR')
     or (j->'net_worth'->>'owed_to_me')::numeric <> 500000
     or (j->'net_worth'->>'total')::numeric <> (select sum(balance) from public.account_balances where currency = 'IDR') + 500000 then
    raise exception 'FAIL net worth %', j->'net_worth';
  end if;
  if jsonb_array_length(j->'accounts') <> 2 then raise exception 'FAIL accounts'; end if;
  passed := passed + 1;

  -- ============ 5. Isolation
  perform set_config('request.jwt.claims', json_build_object('sub', other, 'role', 'authenticated')::text, true);
  j := public.financial_report('IDR', y1, current_date, 'month');
  if (j->'summary'->>'income')::numeric <> 0 or (j->'summary'->>'expense')::numeric <> 0
     or jsonb_array_length(j->'accounts') <> 0 or jsonb_array_length(public.report_currencies()) <> 0 then
    raise exception 'FAIL other user sees data';
  end if;
  passed := passed + 1;

  reset role;
  raise exception 'ALL PASSED (% suites)', passed;
end $$;
