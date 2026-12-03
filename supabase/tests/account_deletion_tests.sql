-- Account deletion with shared groups (Stage 12 fix). Always rolled back.
do $$
declare a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); c uuid := gen_random_uuid(); g uuid; tok text;
begin
  insert into auth.users (id, email, aud, role, raw_user_meta_data, instance_id) values
    (a, 'a_'||a||'@t.io', 'authenticated', 'authenticated', '{}', '00000000-0000-0000-0000-000000000000'),
    (b, 'b_'||b||'@t.io', 'authenticated', 'authenticated', '{}', '00000000-0000-0000-0000-000000000000'),
    (c, 'c_'||c||'@t.io', 'authenticated', 'authenticated', '{}', '00000000-0000-0000-0000-000000000000');
  perform set_config('request.jwt.claims', json_build_object('sub', a)::text, true);
  g := public.create_group('G', null, 'friends', 'IDR');
  tok := public.create_invitation(g, null)->>'token';
  perform set_config('request.jwt.claims', json_build_object('sub', b)::text, true);
  perform public.accept_invitation(tok);
  perform set_config('request.jwt.claims', json_build_object('sub', c)::text, true);
  perform public.accept_invitation(tok);
  perform set_config('request.jwt.claims', json_build_object('sub', a)::text, true);
  perform public.save_group_expense(g, null, 'X', 900, a, current_date, null, 'equal', null, null, null);
  perform set_config('request.jwt.claims', json_build_object('sub', b)::text, true);
  begin perform public.delete_own_account(); raise exception 'FAIL b not blocked';
  exception when others then if sqlerrm not like 'Settle your group balances%' then raise; end if; end;
  perform set_config('request.jwt.claims', json_build_object('sub', a)::text, true);
  perform public.record_payment(g, b, a, 300, 'cash');
  perform set_config('request.jwt.claims', json_build_object('sub', b)::text, true);
  perform public.delete_own_account();
  if exists (select 1 from auth.users where id = b) then raise exception 'FAIL b still exists'; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', a)::text, true);
  begin perform public.delete_own_account(); raise exception 'FAIL a not blocked';
  exception when others then if sqlerrm not like 'Settle your group balances%' then raise; end if; end;
  perform public.record_payment(g, c, a, 300, 'cash');
  perform public.delete_own_account();
  if (select role from public.group_members where group_id = g and user_id = c) <> 'owner' then raise exception 'FAIL heir'; end if;
  if (select count(*) from public.group_expenses where group_id = g) <> 1
     or (select count(*) from public.group_payments where group_id = g) <> 2 then raise exception 'FAIL history lost'; end if;
  if (select count(*) from public._group_balances(g) where net <> 0) <> 0 then raise exception 'FAIL balances changed'; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', c)::text, true);
  perform public.group_overview(g);
  perform public.delete_own_account();
  if exists (select 1 from public.groups where id = g) then raise exception 'FAIL empty group kept'; end if;
  raise exception 'ALL PASSED (account deletion)';
end $$;
