-- "Records only" accounts: their transactions stay visible on the account
-- page but are left out of every total (balances, net worth, dashboard,
-- reports, budgets).

alter table public.accounts
  add column if not exists exclude_from_totals boolean not null default false;

create or replace function public.counts_in_totals(p_account uuid)
returns boolean
language sql
stable
set search_path = ''
as $$
  select not coalesce((select a.exclude_from_totals from public.accounts a where a.id = p_account), false)
$$;

-- Add the filter to the existing total functions (same bodies otherwise).
do $$
declare
  f record;
  d text;
  nd text;
begin
  for f in
    select p.oid, p.proname
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.proname in ('dashboard', 'net_worth_in', 'financial_report',
                         'budget_spent', 'budget_analytics', 'budgets_overview')
  loop
    d := pg_get_functiondef(f.oid);
    nd := replace(d, 'tr.group_id is null', 'tr.group_id is null and public.counts_in_totals(tr.account_id)');
    nd := replace(nd, ' t.group_id is null', ' t.group_id is null and public.counts_in_totals(t.account_id)');
    nd := replace(nd, 'and group_id is null and occurred_on',
                      'and group_id is null and public.counts_in_totals(account_id) and occurred_on');
    nd := replace(nd, 'not a.is_archived', 'not a.is_archived and not a.exclude_from_totals');
    if nd = d then
      raise exception 'records-only filter not applied to %', f.proname;
    end if;
    execute nd;
  end loop;
end $$;
