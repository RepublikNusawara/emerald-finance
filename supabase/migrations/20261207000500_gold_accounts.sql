-- Gold accounts: grams + total invested, valued at the world (spot) gold
-- price per gram in the account's currency. Stored as a holding with
-- exchange 'GOLD' and symbol 'XAU' || currency (e.g. XAUIDR); the
-- `stock-quotes` function caches its price as '<symbol>.G'.

alter table public.accounts drop constraint if exists accounts_type_check;
alter table public.accounts add constraint accounts_type_check
  check (type in ('cash', 'bank', 'ewallet', 'credit_card', 'savings', 'investment', 'gold', 'other'));

create or replace function public.quote_symbol(p_exchange text, p_symbol text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_exchange
           when 'IDX' then p_symbol || '.JK'
           when 'ASX' then p_symbol || '.AX'
           when 'GOLD' then p_symbol || '.G'
           else replace(p_symbol, '.', '-')
         end
$$;

alter table public.investment_holdings drop constraint if exists investment_holdings_exchange_check;
alter table public.investment_holdings
  add constraint investment_holdings_exchange_check check (exchange in ('IDX', 'ASX', 'US', 'GOLD'));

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
  if new.exchange = 'GOLD' then
    if new.symbol !~ '^XAU[A-Z]{3}$' then
      raise exception 'Invalid gold holding' using errcode = '22023';
    end if;
    new.currency := substring(new.symbol from 4 for 3);
  else
    new.currency := case new.exchange when 'IDX' then 'IDR' when 'ASX' then 'AUD' else 'USD' end;
  end if;
  new.notes := nullif(btrim(coalesce(new.notes, '')), '');
  new.updated_at := now();
  if new.account_id is not null then
    select * into a from public.accounts where id = new.account_id;
    if not found or a.user_id <> new.user_id then
      raise exception 'Account not found' using errcode = '23503';
    end if;
    if new.exchange = 'GOLD' then
      if a.type <> 'gold' then
        raise exception 'Choose a gold account' using errcode = '22023';
      end if;
      if a.currency <> new.currency then
        raise exception 'Holding does not match the account exchange' using errcode = '22023';
      end if;
    else
      if a.type <> 'investment' then
        raise exception 'Choose an investment account' using errcode = '22023';
      end if;
      if a.currency <> new.currency or (a.exchange is not null and a.exchange <> new.exchange) then
        raise exception 'Holding does not match the account exchange' using errcode = '22023';
      end if;
    end if;
  end if;
  return new;
end;
$$;
