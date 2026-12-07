-- Stock portfolio (IDX). Each holding = ticker + number of shares + average
-- buy price. Market prices are cached in stock_quotes by the `stock-quotes`
-- Edge Function (delayed quotes) and shared by all users.

create table public.stock_quotes (
  symbol      text primary key,              -- provider symbol, e.g. BBCA.JK
  name        text,
  currency    text,
  price       numeric not null check (price >= 0),
  prev_close  numeric,
  market_time timestamptz,
  source      text,
  fetched_at  timestamptz not null default now()
);
alter table public.stock_quotes enable row level security;
create policy "Signed-in users read quotes" on public.stock_quotes
  for select to authenticated using (true);
revoke all on public.stock_quotes from anon, authenticated;
grant select on public.stock_quotes to authenticated;

create table public.investment_holdings (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  exchange    text not null default 'IDX' check (exchange in ('IDX')),
  symbol      text not null check (symbol ~ '^[A-Z0-9]{1,12}$'),
  shares      numeric not null check (shares > 0),
  avg_price   numeric not null check (avg_price >= 0),
  currency    text not null default 'IDR',
  notes       text check (notes is null or char_length(notes) <= 500),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (user_id, exchange, symbol)
);
create index investment_holdings_user_idx on public.investment_holdings (user_id);

create or replace function public.validate_holding()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.symbol := upper(btrim(new.symbol));
  new.symbol := regexp_replace(new.symbol, '\.JK$', '');
  new.currency := case new.exchange when 'IDX' then 'IDR' else upper(new.currency) end;
  new.notes := nullif(btrim(coalesce(new.notes, '')), '');
  new.updated_at := now();
  return new;
end;
$$;
create trigger investment_holdings_validate
  before insert or update on public.investment_holdings
  for each row execute function public.validate_holding();

alter table public.investment_holdings enable row level security;
create policy "Own holdings: select" on public.investment_holdings
  for select to authenticated using (user_id = (select auth.uid()));
create policy "Own holdings: insert" on public.investment_holdings
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "Own holdings: update" on public.investment_holdings
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Own holdings: delete" on public.investment_holdings
  for delete to authenticated using (user_id = (select auth.uid()));
revoke all on public.investment_holdings from anon;
grant select, insert, update, delete on public.investment_holdings to authenticated;
