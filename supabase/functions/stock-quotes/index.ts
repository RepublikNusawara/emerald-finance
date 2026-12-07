// Refreshes delayed market prices into public.stock_quotes.
// Body: { items?: {exchange: "IDX"|"ASX"|"US", symbol: string}[],
//         symbols?: string[] (IDX, older apps), force?: boolean }.
// Without items it refreshes the caller's own holdings. Quotes newer than
// 15 minutes are reused. Sources (free, no key): Yahoo Finance chart API,
// then the Google Finance page.
import { createClient } from "npm:@supabase/supabase-js@2";
import { cors, json, userClient } from "../_shared/common.ts";

const FRESH_MS = 15 * 60 * 1000;
const UA = "Mozilla/5.0 (compatible; NUSFIN/1.0; +https://republiknusawara.github.io/emerald-finance/)";
const EXCHANGES = ["IDX", "ASX", "US", "GOLD"] as const;
const OZ_GRAMS = 31.1034768;
type Exchange = typeof EXCHANGES[number];
type Item = { exchange: Exchange; symbol: string };

type Quote = {
  symbol: string;
  name: string | null;
  currency: string | null;
  price: number;
  prev_close: number | null;
  market_time: string | null;
  source: string;
};

const CURRENCY: Record<Exchange, string> = { IDX: "IDR", ASX: "AUD", US: "USD", GOLD: "USD" };

function providerSymbol(i: Item): string {
  if (i.exchange === "IDX") return `${i.symbol}.JK`;
  if (i.exchange === "ASX") return `${i.symbol}.AX`;
  if (i.exchange === "GOLD") return `${i.symbol}.G`;
  return i.symbol.replace(/\./g, "-");
}

function clean(ex: string, sym: string): Item | null {
  const exchange = (EXCHANGES as readonly string[]).includes(ex) ? ex as Exchange : null;
  if (!exchange) return null;
  let s = String(sym).toUpperCase().trim();
  if (exchange === "IDX") s = s.replace(/\.JK$/, "");
  if (exchange === "ASX") s = s.replace(/\.AX$/, "");
  if (exchange === "GOLD") return /^XAU[A-Z]{3}$/.test(s) ? { exchange, symbol: s } : null;
  return /^[A-Z0-9][A-Z0-9.\-]{0,11}$/.test(s) ? { exchange, symbol: s } : null;
}

async function fromYahoo(i: Item): Promise<Quote | null> {
  const ysym = providerSymbol(i);
  for (const host of ["query1", "query2"]) {
    try {
      const r = await fetch(
        `https://${host}.finance.yahoo.com/v8/finance/chart/${encodeURIComponent(ysym)}?range=5d&interval=1d`,
        { headers: { "User-Agent": UA, Accept: "application/json" } },
      );
      if (r.status === 404) return null;
      if (!r.ok) continue;
      const j = await r.json();
      const m = j?.chart?.result?.[0]?.meta;
      const price = Number(m?.regularMarketPrice);
      if (!m || !(price > 0)) return null;
      const prev = Number(m.chartPreviousClose ?? m.previousClose);
      return {
        symbol: ysym,
        name: m.longName ?? m.shortName ?? null,
        currency: m.currency ?? CURRENCY[i.exchange],
        price,
        prev_close: prev > 0 ? prev : null,
        market_time: m.regularMarketTime ? new Date(m.regularMarketTime * 1000).toISOString() : null,
        source: "yahoo",
      };
    } catch (_) { /* try next host */ }
  }
  throw new Error("yahoo unavailable");
}

async function fromGoogle(i: Item): Promise<Quote | null> {
  const markets = i.exchange === "IDX" ? ["IDX"] : i.exchange === "ASX" ? ["ASX"] : ["NASDAQ", "NYSE", "NYSEARCA"];
  for (const mk of markets) {
    const r = await fetch(`https://www.google.com/finance/quote/${encodeURIComponent(i.symbol)}:${mk}?hl=en`, {
      headers: { "User-Agent": UA, "Accept-Language": "en" },
    });
    if (!r.ok) continue;
    const html = await r.text();
    const last = html.match(/data-last-price="([0-9.]+)"/);
    if (!last) continue;
    const price = Number(last[1]);
    if (!(price > 0)) continue;
    const prev = html.match(/Previous close<\/div>.*?>[^0-9<]*([0-9.,]+)</s);
    const name = html.match(/<div class="zzDege">([^<]+)<\/div>/);
    return {
      symbol: providerSymbol(i),
      name: name ? name[1] : null,
      currency: CURRENCY[i.exchange],
      price,
      prev_close: prev ? Number(prev[1].replace(/,/g, "")) || null : null,
      market_time: null,
      source: "google",
    };
  }
  return null;
}

/** Last price and previous close of a Yahoo symbol. */
async function yahooMeta(sym: string): Promise<{ price: number; prev: number | null } | null> {
  for (const host of ["query1", "query2"]) {
    try {
      const r = await fetch(
        `https://${host}.finance.yahoo.com/v8/finance/chart/${encodeURIComponent(sym)}?range=5d&interval=1d`,
        { headers: { "User-Agent": UA, Accept: "application/json" } },
      );
      if (!r.ok) continue;
      const m = (await r.json())?.chart?.result?.[0]?.meta;
      const price = Number(m?.regularMarketPrice);
      if (!(price > 0)) continue;
      const prev = Number(m.chartPreviousClose ?? m.previousClose);
      return { price, prev: prev > 0 ? prev : null };
    } catch (_) { /* next host */ }
  }
  return null;
}

/** Last price from a Google Finance quote page (e.g. "XAU-USD", "USD-IDR"). */
async function googlePrice(pair: string): Promise<number | null> {
  try {
    const r = await fetch(`https://www.google.com/finance/quote/${pair}?hl=en`, {
      headers: { "User-Agent": UA, "Accept-Language": "en" },
    });
    if (!r.ok) return null;
    const m = (await r.text()).match(/data-last-price="([0-9.]+)"/);
    const v = m ? Number(m[1]) : NaN;
    return v > 0 ? v : null;
  } catch (_) {
    return null;
  }
}

/** World gold price per gram in the currency named by the symbol (XAU + ccy). */
async function goldQuote(i: Item): Promise<Quote | null> {
  const cur = i.symbol.slice(3);
  let oz = await yahooMeta("GC=F");
  let source = "yahoo";
  if (!oz) {
    const g = await googlePrice("XAU-USD");
    if (!g) return null;
    oz = { price: g, prev: null };
    source = "google";
  }
  let fx = { price: 1, prev: 1 as number | null };
  if (cur !== "USD") {
    const y = await yahooMeta(`USD${cur}=X`);
    if (y) {
      fx = { price: y.price, prev: y.prev ?? y.price };
    } else {
      const g = await googlePrice(`USD-${cur}`);
      if (!g) return null;
      fx = { price: g, prev: g };
    }
  }
  const price = (oz.price * fx.price) / OZ_GRAMS;
  const prev = oz.prev ? (oz.prev * (fx.prev ?? fx.price)) / OZ_GRAMS : null;
  return {
    symbol: providerSymbol(i),
    name: `Gold (per gram, ${cur})`,
    currency: cur,
    price: Math.round(price * 100) / 100,
    prev_close: prev ? Math.round(prev * 100) / 100 : null,
    market_time: new Date().toISOString(),
    source,
  };
}

async function quote(i: Item): Promise<Quote | null> {
  if (i.exchange === "GOLD") return await goldQuote(i);
  try {
    const q = await fromYahoo(i);
    if (q) return q;
  } catch (_) { /* fall through */ }
  try {
    return await fromGoogle(i);
  } catch (_) {
    return null;
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const who = await userClient(req);
  if (who instanceof Response) return who;

  let body: { items?: { exchange: string; symbol: string }[]; symbols?: string[]; force?: boolean } = {};
  try { body = await req.json(); } catch { /* empty body */ }

  let raw: { exchange: string; symbol: string }[];
  if (Array.isArray(body.items) && body.items.length > 0) {
    raw = body.items;
  } else if (Array.isArray(body.symbols) && body.symbols.length > 0) {
    raw = body.symbols.map((s) => ({ exchange: "IDX", symbol: String(s) }));
  } else {
    const { data, error } = await who.db.from("investment_holdings").select("exchange, symbol");
    if (error) return json({ ok: false, error: error.message }, 500);
    raw = data ?? [];
  }
  const seen = new Set<string>();
  const items: Item[] = [];
  for (const r of raw) {
    const i = clean(r.exchange, r.symbol);
    if (!i) continue;
    const k = providerSymbol(i);
    if (seen.has(k)) continue;
    seen.add(k);
    items.push(i);
    if (items.length >= 60) break;
  }
  if (items.length === 0) return json({ ok: true, quotes: [], missing: [] });

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });

  const { data: cached } = await admin.from("stock_quotes").select("*").in("symbol", items.map(providerSymbol));
  const bySym = new Map<string, Record<string, unknown>>((cached ?? []).map((q: Record<string, unknown>) => [q.symbol as string, q]));
  const now = Date.now();
  const stale = items.filter((i) => {
    const q = bySym.get(providerSymbol(i));
    return body.force || !q || now - new Date(q.fetched_at as string).getTime() > FRESH_MS;
  });

  const missing: string[] = [];
  const fresh: Quote[] = [];
  for (let k = 0; k < stale.length; k += 6) {
    const batch = stale.slice(k, k + 6);
    const got = await Promise.all(batch.map((i) => quote(i)));
    got.forEach((q, n) => {
      const i = batch[n];
      if (q) fresh.push(q);
      else if (!bySym.has(providerSymbol(i))) missing.push(`${i.exchange}:${i.symbol}`);
    });
  }
  if (fresh.length > 0) {
    const rows = fresh.map((q) => ({ ...q, fetched_at: new Date().toISOString() }));
    const { error } = await admin.from("stock_quotes").upsert(rows, { onConflict: "symbol" });
    if (error) return json({ ok: false, error: error.message }, 500);
    for (const r of rows) bySym.set(r.symbol, r);
  }

  const quotes = items.map((i) => bySym.get(providerSymbol(i))).filter(Boolean);
  return json({ ok: true, quotes, missing, refreshed: fresh.length });
});
