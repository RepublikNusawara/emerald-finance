-- Several receipts per shared expense (up to 10).
-- receipt_paths is the full list; receipt_path stays as the first one so older
-- app versions and has_receipt keep working. A trigger keeps them in sync.

alter table public.group_expenses
  add column if not exists receipt_paths text[] not null default '{}';
update public.group_expenses
   set receipt_paths = array[receipt_path]
 where receipt_path is not null and cardinality(receipt_paths) = 0;
alter table public.group_expenses
  add constraint group_expenses_receipts_max check (cardinality(receipt_paths) <= 10);

create or replace function public._sync_receipt_paths()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    if cardinality(new.receipt_paths) > 0 then
      new.receipt_path := new.receipt_paths[1];
    elsif new.receipt_path is not null then
      new.receipt_paths := array[new.receipt_path];
    end if;
  elsif new.receipt_paths is distinct from old.receipt_paths then
    new.receipt_path := new.receipt_paths[1];
  elsif new.receipt_path is distinct from old.receipt_path then
    -- An older app replaced/removed the single receipt.
    new.receipt_paths := case when new.receipt_path is null then '{}'::text[] else array[new.receipt_path] end;
  end if;
  return new;
end;
$$;
revoke execute on function public._sync_receipt_paths() from public, anon, authenticated;

drop trigger if exists group_expenses_sync_receipts on public.group_expenses;
create trigger group_expenses_sync_receipts
  before insert or update of receipt_path, receipt_paths on public.group_expenses
  for each row execute function public._sync_receipt_paths();

-- Same as save_group_expense, with a list of receipts. Atomic.
create or replace function public.save_group_expense_receipts(
  p_group uuid, p_expense uuid, p_description text, p_amount numeric, p_paid_by uuid,
  p_date date, p_category uuid, p_method text, p_notes text, p_receipt_paths text[], p_splits jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  paths text[];
  eid uuid;
begin
  -- Drop duplicates, keep order.
  select coalesce(array_agg(x order by o), '{}') into paths
    from (select x, min(o) as o
            from unnest(coalesce(p_receipt_paths, '{}'::text[])) with ordinality t(x, o)
           group by x) d;
  if cardinality(paths) > 10 then
    raise exception 'Up to 10 receipts per expense' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(paths) x where x is null or split_part(x, '/', 1) <> p_group::text) then
    raise exception 'Invalid receipt' using errcode = '23514';
  end if;

  eid := public.save_group_expense(p_group, p_expense, p_description, p_amount, p_paid_by,
                                   p_date, p_category, p_method, p_notes, paths[1], p_splits);
  update public.group_expenses set receipt_paths = paths where id = eid;
  return eid;
end;
$$;
revoke execute on function public.save_group_expense_receipts(uuid, uuid, text, numeric, uuid, date, uuid, text, text, text[], jsonb) from public, anon;
grant execute on function public.save_group_expense_receipts(uuid, uuid, text, numeric, uuid, date, uuid, text, text, text[], jsonb) to authenticated;
