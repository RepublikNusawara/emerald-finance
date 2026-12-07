-- Investment accounts: pick an exchange (IDX / ASX / US) and link holdings to
-- an account. An investment account's balance = cash (transactions) + market
-- value of its holdings (last cached price, or average price when none yet).

alter table public.accounts
  add column if not exists exchange text check (exchange in ('IDX', 'ASX', 'US'));

-- Provider (Yahoo) symbol for a holding.
create or replace function public.quote_symbol(p_exchange text, p_symbol text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_exchange
           when 'IDX' then p_symbol || '.JK'
           when 'ASX' then p_symbol || '.AX'
           else replace(p_symbol, '.', '-')
         end
$$;

alter table public.investment_holdings
  add column if not exists account_id uuid references public.accounts (id) on delete set null;
create index if not exists investment_holdings_account_idx on public.investment_holdings (account_id);

alter table public.investment_holdings drop constraint if exists investment_holdings_exchange_check;
alter table public.investment_holdings
  add constraint investment_holdings_exchange_check check (exchange in ('IDX', 'ASX', 'US'));
alter table public.investment_holdings drop constraint if exists investment_holdings_symbol_check;
alter table public.investment_holdings
  add constraint investment_holdings_symbol_check check (symbol ~ '^[A-Z0-9][A-Z0-9.\-]{0,11}$');

-- The same stock may sit in two different brokers.
alter table public.investment_holdings drop constraint if exists investment_holdings_user_id_exchange_symbol_key;
create unique index if not exists investment_holdings_unique
  on public.investment_holdings (user_id, coalesce(account_id, '00000000-0000-0000-0000-000000000000'::uuid), exchange, symbol);

create or replace function public.validate_holding()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  a record;
begin
  new.symbol := upper(btrim(new.symbol));
  new.symbol := case new.exchange
                  when 'IDX' then regexp_replace(new.symbol, '\.JK$', '')
                  when 'ASX' then regexp_replace(new.symbol, '\.AX$', '')
                  else new.symbol
                end;
  new.currency := case new.exchange when 'IDX' then 'IDR' when 'ASX' then 'AUD' else 'USD' end;
  new.notes := nullif(btrim(coalesce(new.notes, '')), '');
  new.updated_at := now();
  if new.account_id is not null then
    select * into a from public.accounts where id = new.account_id;
    if not found or a.user_id <> new.user_id then
      raise exception 'Account not found' using errcode = '23503';
    end if;
    if a.type <> 'investment' then
      raise exception 'Choose an investment account' using errcode = '22023';
    end if;
    if a.currency <> new.currency or (a.exchange is not null and a.exchange <> new.exchange) then
      raise exception 'Holding does not match the account exchange' using errcode = '22023';
    end if;
  end if;
  return new;
end;
$$;

-- Balance view: same columns as before + cash_balance and holdings_value.
create or replace view public.account_balances
with (security_invoker = true)
as
select x.account_id, x.user_id, x.currency,
       x.cash_balance + x.holdings_value as balance,
       x.cash_balance, x.holdings_value
  from (
    select a.id as account_id, a.user_id, a.currency,
           a.opening_balance
             + coalesce((select sum(case t.type when 'income' then t.amount else -t.amount end)
                           from public.transactions t where t.account_id = a.id), 0)
             + coalesce((select sum(t.transfer_amount)
                           from public.transactions t where t.transfer_account_id = a.id), 0)
             + coalesce((select sum(m.amount)
                           from public.debt_movements m where m.account_id = a.id), 0) as cash_balance,
           coalesce((select sum(h.shares * coalesce(q.price, h.avg_price))
                       from public.investment_holdings h
                       left join public.stock_quotes q on q.symbol = public.quote_symbol(h.exchange, h.symbol)
                      where h.account_id = a.id), 0) as holdings_value
      from public.accounts a
  ) x;
grant select on public.account_balances to authenticated;
revoke all on public.account_balances from anon;
