-- Stage 05 — Accounts & wallets
--   * cross-currency transfers require an exchange rate
--   * idempotency key (client_ref) prevents accidental duplicate saves
--   * archived accounts cannot receive new transactions

alter table public.transactions
  add column exchange_rate numeric(20, 8) check (exchange_rate > 0),
  add column client_ref uuid;

create unique index transactions_client_ref_once
  on public.transactions (user_id, client_ref) where client_ref is not null;

create or replace function public.validate_transaction()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  src record;
  dst record;
  cat record;
  rec_owner uuid;
  account_changed boolean;
begin
  select user_id, currency, is_archived into src from public.accounts where id = new.account_id;
  if not found or src.user_id <> new.user_id then
    raise exception 'Account not found' using errcode = '23503';
  end if;
  new.currency := src.currency;

  account_changed := tg_op = 'INSERT'
    or new.account_id is distinct from old.account_id
    or new.transfer_account_id is distinct from old.transfer_account_id;

  if src.is_archived and account_changed then
    raise exception 'Account is archived' using errcode = '23514';
  end if;

  if new.attachment_path is not null
     and split_part(new.attachment_path, '/', 1) <> new.user_id::text then
    raise exception 'Invalid attachment' using errcode = '23514';
  end if;

  if new.recurring_id is not null then
    select user_id into rec_owner from public.recurring_transactions where id = new.recurring_id;
    if not found or rec_owner <> new.user_id then
      raise exception 'Recurring schedule not found' using errcode = '23503';
    end if;
  end if;

  if new.type = 'transfer' then
    select user_id, currency, is_archived into dst from public.accounts where id = new.transfer_account_id;
    if not found or dst.user_id <> new.user_id then
      raise exception 'Destination account not found' using errcode = '23503';
    end if;
    if dst.is_archived and account_changed then
      raise exception 'Account is archived' using errcode = '23514';
    end if;
    if dst.currency = src.currency then
      new.transfer_amount := new.amount;
      new.exchange_rate := null;
    else
      -- Different currencies: an exchange rate is mandatory.
      if new.exchange_rate is null and new.transfer_amount is null then
        raise exception 'Exchange rate is required for cross-currency transfers' using errcode = '23514';
      end if;
      if new.transfer_amount is null then
        new.transfer_amount := round(new.amount * new.exchange_rate, 2);
      end if;
      if new.exchange_rate is null then
        new.exchange_rate := round(new.transfer_amount / new.amount, 8);
      end if;
    end if;
    new.category_id := null;
    new.merchant := null;
  else
    new.transfer_account_id := null;
    new.transfer_amount := null;
    new.exchange_rate := null;
    if new.type = 'income' then
      new.merchant := null;
    end if;
    if new.category_id is not null then
      select user_id, kind into cat from public.transaction_categories where id = new.category_id;
      if not found or (cat.user_id is not null and cat.user_id <> new.user_id) then
        raise exception 'Category not found' using errcode = '23503';
      end if;
      if cat.kind <> new.type then
        raise exception 'Category does not match transaction type' using errcode = '23514';
      end if;
    end if;
  end if;

  new.updated_at := now();
  return new;
end;
$$;

-- Recurring schedules on archived accounts pause instead of failing.
create or replace function public._process_recurring(p_uid uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
  due date;
  n integer;
  created integer := 0;
  guard integer;
  inserted integer;
begin
  for r in
    select rt.* from public.recurring_transactions rt
     where rt.status = 'active'
       and rt.next_run_date <= current_date
       and (p_uid is null or rt.user_id = p_uid)
     for update skip locked
  loop
    if exists (select 1 from public.accounts a where a.id = r.account_id and a.is_archived) then
      update public.recurring_transactions set status = 'paused' where id = r.id;
      continue;
    end if;
    n := r.occurrences;
    due := r.next_run_date;
    guard := 0;
    while due <= current_date and (r.end_date is null or due <= r.end_date) and guard < 400 loop
      insert into public.transactions
        (user_id, account_id, type, amount, category_id, description, merchant, notes, occurred_on, recurring_id)
      values
        (r.user_id, r.account_id, r.type, r.amount, r.category_id, r.description, r.merchant, r.notes, due, r.id)
      on conflict (recurring_id, occurred_on) where recurring_id is not null do nothing;
      get diagnostics inserted = row_count;
      created := created + inserted;
      n := n + 1;
      due := public.recurring_occurrence(r.start_date, r.frequency, n);
      guard := guard + 1;
    end loop;

    update public.recurring_transactions
       set occurrences = n,
           last_run_date = current_date
     where id = r.id;
  end loop;
  return created;
end;
$$;

revoke execute on function public._process_recurring(uuid) from public, anon, authenticated;
