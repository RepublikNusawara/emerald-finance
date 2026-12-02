-- Settlement engine tests. Runs inside one DO block and always rolls back:
-- it ends with `raise exception 'ALL PASSED …'` on success or 'FAIL …'.
do $$
declare
  alex uuid := gen_random_uuid(); dan uuid := gen_random_uuid();
  mike uuid := gen_random_uuid(); you uuid := gen_random_uuid();
  eve uuid := gen_random_uuid(); out_ uuid := gen_random_uuid();
  g uuid; g2 uuid; g3 uuid; tok text; p1 uuid; p2 uuid; p3 uuid; ref uuid := gen_random_uuid();
  ov jsonb; plan jsonb; n int; ok boolean; passed int := 0;

  -- helpers (inline as local blocks below)
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data, instance_id) values
    (alex, 'alex_'||alex||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Alex"}', '00000000-0000-0000-0000-000000000000'),
    (dan,  'dan_'||dan||'@t.io',   'authenticated', 'authenticated', '{"full_name":"Daniel"}', '00000000-0000-0000-0000-000000000000'),
    (mike, 'mike_'||mike||'@t.io', 'authenticated', 'authenticated', '{"full_name":"Michael"}', '00000000-0000-0000-0000-000000000000'),
    (you,  'you_'||you||'@t.io',   'authenticated', 'authenticated', '{"full_name":"You"}', '00000000-0000-0000-0000-000000000000'),
    (eve,  'eve_'||eve||'@t.io',   'authenticated', 'authenticated', '{"full_name":"Eve"}', '00000000-0000-0000-0000-000000000000'),
    (out_, 'out_'||out_||'@t.io',  'authenticated', 'authenticated', '{"full_name":"Outsider"}', '00000000-0000-0000-0000-000000000000');

  -- ============ 1. EQUAL — the Alex/Daniel/Michael/You example (USD)
  perform set_config('request.jwt.claims', json_build_object('sub', alex)::text, true);
  g := public.create_group('Trip', null, 'travel', 'USD');
  tok := public.create_invitation(g, null)->>'token';
  foreach p1 in array array[dan, mike, you] loop
    perform set_config('request.jwt.claims', json_build_object('sub', p1)::text, true);
    perform public.accept_invitation(tok);
  end loop;
  perform set_config('request.jwt.claims', json_build_object('sub', alex)::text, true);
  perform public.save_group_expense(g, null, 'Villa', 400, alex, current_date, null, 'equal', null, null, null);
  perform public.save_group_expense(g, null, 'Car',   300, dan,  current_date, null, 'equal', null, null, null);
  perform public.save_group_expense(g, null, 'Food',  300, mike, current_date, null, 'equal', null, null, null);
  perform public.save_group_expense(g, null, 'Boat',  200, you,  current_date, null, 'equal', null, null, null);

  ov := public.group_overview(g);
  if (ov->>'total_expenses')::numeric <> 1200 then raise exception 'FAIL equal total %', ov->>'total_expenses'; end if;
  if (select (m->>'net')::numeric from jsonb_array_elements(ov->'members') m where (m->>'user_id')::uuid = alex) <> 100
     or (select (m->>'net')::numeric from jsonb_array_elements(ov->'members') m where (m->>'user_id')::uuid = dan) <> 0
     or (select (m->>'net')::numeric from jsonb_array_elements(ov->'members') m where (m->>'user_id')::uuid = mike) <> 0
     or (select (m->>'net')::numeric from jsonb_array_elements(ov->'members') m where (m->>'user_id')::uuid = you) <> -100
     or (select (m->>'share')::numeric from jsonb_array_elements(ov->'members') m where (m->>'user_id')::uuid = you) <> 300 then
    raise exception 'FAIL equal nets %', ov->'members';
  end if;
  plan := ov->'suggestions';
  if jsonb_array_length(plan) <> 1 or (plan->0->>'from')::uuid <> you or (plan->0->>'to')::uuid <> alex
     or (plan->0->>'amount')::numeric <> 100 then
    raise exception 'FAIL equal plan %', plan;
  end if;
  passed := passed + 1;

  -- ============ 2. PARTIAL payments + confirmation rules
  perform set_config('request.jwt.claims', json_build_object('sub', you)::text, true);
  p1 := public.record_payment(g, you, alex, 40, 'bank_transfer', 'first part', null, ref);
  -- same client_ref → same payment, no duplicate
  if public.record_payment(g, you, alex, 40, 'bank_transfer', 'first part', null, ref) <> p1 then
    raise exception 'FAIL duplicate client_ref';
  end if;
  if (select count(*) from public.group_payments where group_id = g) <> 1 then raise exception 'FAIL duplicate rows'; end if;
  -- pending does not reduce the balance…
  if (select net from public._group_balances(g) where user_id = you) <> -100 then raise exception 'FAIL pending changed net'; end if;
  -- …but the plan only asks for the rest
  plan := public.group_overview(g)->'suggestions';
  if (plan->0->>'amount')::numeric <> 60 then raise exception 'FAIL plan after pending %', plan; end if;
  -- cannot over-pay beyond what is still open (100 − 40 pending)
  begin
    perform public.record_payment(g, you, alex, 70, 'cash');
    raise exception 'FAIL overpay allowed';
  exception when others then
    if sqlerrm not like 'Payment exceeds%' then raise; end if;
  end;
  -- payer cannot confirm their own payment
  begin
    perform public.confirm_payment(p1);
    raise exception 'FAIL self-confirm allowed';
  exception when others then
    if sqlerrm not like 'Only the receiver%' then raise; end if;
  end;
  -- outsider cannot see or touch it
  perform set_config('request.jwt.claims', json_build_object('sub', out_)::text, true);
  begin perform public.confirm_payment(p1); raise exception 'FAIL outsider confirm';
  exception when others then if sqlerrm not like 'Group not found%' then raise; end if; end;
  -- a member who is neither payer nor receiver cannot record for others
  perform set_config('request.jwt.claims', json_build_object('sub', dan)::text, true);
  begin perform public.record_payment(g, you, alex, 10, 'cash'); raise exception 'FAIL third-party record';
  exception when others then if sqlerrm not like 'Only the payer or the receiver%' then raise; end if; end;
  -- receiver confirms → balance drops by 40
  perform set_config('request.jwt.claims', json_build_object('sub', alex)::text, true);
  perform public.confirm_payment(p1);
  if (select net from public._group_balances(g) where user_id = you) <> -60
     or (select net from public._group_balances(g) where user_id = alex) <> 60 then
    raise exception 'FAIL partial confirm nets';
  end if;
  begin perform public.confirm_payment(p1); raise exception 'FAIL double confirm';
  exception when others then if sqlerrm not like 'This payment is no longer pending%' then raise; end if; end;
  -- second partial: rejected → no effect
  perform set_config('request.jwt.claims', json_build_object('sub', you)::text, true);
  p2 := public.record_payment(g, you, alex, 60, 'e_wallet');
  perform set_config('request.jwt.claims', json_build_object('sub', alex)::text, true);
  begin perform public.reject_payment(p2, ' '); raise exception 'FAIL reject without reason';
  exception when others then if sqlerrm not like 'Give a reason%' then raise; end if; end;
  perform public.reject_payment(p2, 'Not received yet');
  if (select net from public._group_balances(g) where user_id = you) <> -60 then raise exception 'FAIL rejected changed net'; end if;
  -- third: payer cancels their pending payment
  perform set_config('request.jwt.claims', json_build_object('sub', you)::text, true);
  p3 := public.record_payment(g, you, alex, 30, 'cash');
  perform public.cancel_payment(p3);
  if (select status from public.group_payments where id = p3) <> 'cancelled' then raise exception 'FAIL cancel'; end if;
  -- cannot leave while owing
  begin perform public.leave_group(g); raise exception 'FAIL leave with debt';
  exception when others then if sqlerrm not like 'Settle your balances%' then raise; end if; end;
  -- receiver records the rest himself → confirmed immediately, all settled
  perform set_config('request.jwt.claims', json_build_object('sub', alex)::text, true);
  perform public.record_payment(g, you, alex, 60, 'cash');
  ov := public.group_overview(g);
  if jsonb_array_length(ov->'suggestions') <> 0
     or exists (select 1 from jsonb_array_elements(ov->'members') m where (m->>'net')::numeric <> 0) then
    raise exception 'FAIL not fully settled %', ov->'members';
  end if;
  begin perform public.record_payment(g, you, alex, 1, 'cash'); raise exception 'FAIL pay when settled';
  exception when others then if sqlerrm not like 'Nothing to settle%' then raise; end if; end;
  passed := passed + 1;

  -- ============ 3. CUSTOM split (exact + percentage, decimals)
  perform set_config('request.jwt.claims', json_build_object('sub', dan)::text, true);
  perform public.save_group_expense(g, null, 'Tickets', 100.00, dan, current_date, null, 'exact', null, null,
    jsonb_build_array(jsonb_build_object('user_id', alex, 'value', 10.50),
                      jsonb_build_object('user_id', mike, 'value', 39.50),
                      jsonb_build_object('user_id', you,  'value', 50.00)));
  perform public.save_group_expense(g, null, 'Snacks', 10.00, mike, current_date, null, 'percentage', null, null,
    jsonb_build_array(jsonb_build_object('user_id', alex, 'value', 33.3333),
                      jsonb_build_object('user_id', dan,  'value', 33.3333),
                      jsonb_build_object('user_id', you,  'value', 33.3334)));
  ov := public.group_overview(g);
  if (select sum((m->>'net')::numeric) from jsonb_array_elements(ov->'members') m) <> 0 then
    raise exception 'FAIL custom nets do not sum to zero';
  end if;
  -- dan: +100 −3.33 = 96.67 ; mike: +10 −39.50 = −29.50 ; alex: −10.50 −3.33 = −13.83 ; you: −50 −3.34 = −53.34
  if (select (m->>'net')::numeric from jsonb_array_elements(ov->'members') m where (m->>'user_id')::uuid = dan) <> 96.67
     or (select (m->>'net')::numeric from jsonb_array_elements(ov->'members') m where (m->>'user_id')::uuid = mike) <> -29.50
     or (select (m->>'net')::numeric from jsonb_array_elements(ov->'members') m where (m->>'user_id')::uuid = alex) <> -13.83
     or (select (m->>'net')::numeric from jsonb_array_elements(ov->'members') m where (m->>'user_id')::uuid = you) <> -53.34 then
    raise exception 'FAIL custom nets %', ov->'members';
  end if;
  if jsonb_array_length(ov->'suggestions') <> 3
     or (select sum((x->>'amount')::numeric) from jsonb_array_elements(ov->'suggestions') x) <> 96.67 then
    raise exception 'FAIL custom plan %', ov->'suggestions';
  end if;
  begin
    perform set_config('request.jwt.claims', json_build_object('sub', you)::text, true);
    perform public.record_payment(g, you, dan, 0.001, 'cash');
    raise exception 'FAIL sub-cent amount';
  exception when others then if sqlerrm not like 'Invalid amount%' then raise; end if; end;
  passed := passed + 1;

  -- ============ 4. MULTIPLE debtors, and chain collapsing (min transfers)
  perform set_config('request.jwt.claims', json_build_object('sub', eve)::text, true);
  g2 := public.create_group('House', null, 'housemates', 'IDR');
  tok := public.create_invitation(g2, null)->>'token';
  foreach p1 in array array[alex, dan, mike, you] loop
    perform set_config('request.jwt.claims', json_build_object('sub', p1)::text, true);
    perform public.accept_invitation(tok);
  end loop;
  perform set_config('request.jwt.claims', json_build_object('sub', eve)::text, true);
  perform public.save_group_expense(g2, null, 'Rent', 5000000, eve, current_date, null, 'equal', null, null, null);
  plan := public.group_overview(g2)->'suggestions';
  if jsonb_array_length(plan) <> 4
     or exists (select 1 from jsonb_array_elements(plan) x where (x->>'to')::uuid <> eve or (x->>'amount')::numeric <> 1000000) then
    raise exception 'FAIL multi-debtor plan %', plan;
  end if;
  -- two of them pay; the others still owe the same
  perform set_config('request.jwt.claims', json_build_object('sub', eve)::text, true);
  perform public.record_payment(g2, alex, eve, 1000000, 'bank_transfer');
  perform public.record_payment(g2, dan, eve, 400000, 'cash');
  plan := public.group_overview(g2)->'suggestions';
  if jsonb_array_length(plan) <> 3
     or (select sum((x->>'amount')::numeric) from jsonb_array_elements(plan) x) <> 2600000 then
    raise exception 'FAIL multi-debtor after payments %', plan;
  end if;

  -- chain: A pays for B, B pays for C  → only C→A needed, not 2 transfers
  perform set_config('request.jwt.claims', json_build_object('sub', alex)::text, true);
  g3 := public.create_group('Chain', null, 'friends', 'IDR');
  tok := public.create_invitation(g3, null)->>'token';
  foreach p1 in array array[dan, mike] loop
    perform set_config('request.jwt.claims', json_build_object('sub', p1)::text, true);
    perform public.accept_invitation(tok);
  end loop;
  perform set_config('request.jwt.claims', json_build_object('sub', alex)::text, true);
  perform public.save_group_expense(g3, null, 'A for B', 50000, alex, current_date, null, 'selected', null, null,
    jsonb_build_array(jsonb_build_object('user_id', dan)));
  perform public.save_group_expense(g3, null, 'B for C', 50000, dan, current_date, null, 'selected', null, null,
    jsonb_build_array(jsonb_build_object('user_id', mike)));
  plan := public.group_overview(g3)->'suggestions';
  if jsonb_array_length(plan) <> 1 or (plan->0->>'from')::uuid <> mike or (plan->0->>'to')::uuid <> alex
     or (plan->0->>'amount')::numeric <> 50000 then
    raise exception 'FAIL chain collapse %', plan;
  end if;
  passed := passed + 1;

  -- ============ 5. Isolation: RLS on payments
  perform set_config('request.jwt.claims', json_build_object('sub', out_, 'role', 'authenticated')::text, true);
  set local role authenticated;
  n := (select count(*) from public.group_payments);
  reset role;
  if n <> 0 then raise exception 'FAIL outsider sees % payments', n; end if;
  passed := passed + 1;

  raise exception 'ALL PASSED (% suites)', passed;
end $$;
