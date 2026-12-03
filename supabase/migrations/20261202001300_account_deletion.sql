-- Stage 12 QA fix — account deletion with shared groups.
--
-- Defect: deleting an account failed for anyone who had ever been in a shared
-- expense (FKs without ON DELETE), and deleting a group creator would have
-- cascaded the whole group away for every other member; group payments would
-- also have cascaded, changing other members' balances.
--
-- Fix: shared-group history keeps the user id (no FK to auth.users), so other
-- members' records and balances never change. Deletion is blocked while the
-- user still has open group balances or pending payments. Ownership moves to
-- the longest-standing member; a group left empty is removed.

alter table public.group_expenses drop constraint if exists group_expenses_paid_by_fkey;
alter table public.group_expenses drop constraint if exists group_expenses_created_by_fkey;
alter table public.group_expense_splits drop constraint if exists group_expense_splits_user_id_fkey;
alter table public.group_expense_splits drop constraint if exists group_expense_splits_settled_by_fkey;
alter table public.group_payments drop constraint if exists group_payments_from_user_fkey;
alter table public.group_payments drop constraint if exists group_payments_to_user_fkey;
alter table public.group_payments drop constraint if exists group_payments_recorded_by_fkey;
alter table public.groups drop constraint if exists groups_created_by_fkey;

-- Groups where the caller still owes / is owed / has pending payments.
create or replace function public.account_deletion_blockers()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('group_id', g.id, 'name', g.name, 'net', b.net,
                                               'pending', b.pending_out + b.pending_in)), '[]'::jsonb)
    from public.group_members m
    join public.groups g on g.id = m.group_id
    cross join lateral public._group_balances(g.id) b
   where m.user_id = public._uid() and b.user_id = m.user_id
     and (b.net <> 0 or b.pending_out <> 0 or b.pending_in <> 0)
$$;
revoke execute on function public.account_deletion_blockers() from public, anon;
grant execute on function public.account_deletion_blockers() to authenticated;

create or replace function public.delete_own_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  blockers jsonb;
  m record;
  heir uuid;
begin
  if uid is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;
  blockers := public.account_deletion_blockers();
  if jsonb_array_length(blockers) > 0 then
    raise exception 'Settle your group balances before deleting your account (%)',
      (select string_agg(x->>'name', ', ') from jsonb_array_elements(blockers) x)
      using errcode = '23514';
  end if;

  for m in select group_id, role from public.group_members where user_id = uid loop
    perform public._lock_group(m.group_id);
    delete from public.group_members where group_id = m.group_id and user_id = uid;
    if m.role = 'owner' then
      select user_id into heir from public.group_members
       where group_id = m.group_id order by joined_at limit 1;
      if heir is null then
        delete from public.groups where id = m.group_id;
      else
        update public.group_members set role = 'owner' where group_id = m.group_id and user_id = heir;
      end if;
    end if;
  end loop;

  delete from auth.users where id = uid;
end;
$$;
revoke execute on function public.delete_own_account() from public, anon;
grant execute on function public.delete_own_account() to authenticated;
