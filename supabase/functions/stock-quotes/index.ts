// Refreshes delayed market prices for IDX stocks into public.stock_quotes.
// Body: { symbols?: string[], force?: boolean }. Without symbols it refreshes
// the caller's own holdings. Quotes newer than 15 minutes are reused.
// Sources (free, no key): Yahoo Finance chart API, then Google Finance page.
import { createClient } from "npm:@supabase/supabase-js@2";
import { cors, json, userClient } from "../_shared/common.ts";

const FRESH_MS = 15 * 60 * 1000;
const UA = "Mozilla/5.0 (compatible; NUSFIN/1.0; +https://republiknusawara.github.io/emerald-finance/)";

type Quote = {
  symbol: string;
  name: string | null;
  currency: string | null;
  price: number;
  prev_close: number | null;
  market_time: string | null;
  source: string;
};

async function fromYahoo(code: string): Promise<Quote | null> {
  const ysym = `${code}.JK`;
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
        currency: m.currency ?? "IDR",
        price,
        prev_close: prev > 0 ? prev : null,
        market_time: m.regularMarketTime ? new Date(m.regularMarketTime * 1000).toISOString() : null,
        source: "yahoo",
      };
    } catch (_) { /* try next host */ }
  }
  throw new Error("yahoo unavailable");
}

async function fromGoogle(code: string): Promise<Quote | null> {
  const r = await fetch(`https://www.google.com/finance/quote/${encodeURIComponent(code)}:IDX?hl=en`, {
    headers: { "User-Agent": UA, "Accept-Language": "en" },
  });
  if (!r.ok) return null;
  const html = await r.text();
  const last = html.match(/data-last-price="([0-9.]+)"/);
  if (!last) return null;
  const price = Number(last[1]);
  if (!(price > 0)) return null;
  const prev = html.match(/Previous close<\/div>.*?>(?:Rp|IDR)?\s*([0-9.,]+)</s);
  const name = html.match(/<div class="zzDege">([^<]+)<\/div>/);
  return {
    symbol: `${code}.JK`,
    name: name ? name[1] : null,
    currency: "IDR",
    price,
    prev_close: prev ? Number(prev[1].replace(/,/g, "")) || null : null,
    market_time: null,
    source: "google",
  };
}

async function quote(code: string): Promise<Quote | null> {
  try {
    const q = await fromYahoo(code);
    if (q) return q;
  } catch (_) { /* fall through */ }
  try {
    return await fromGoogle(code);
  } catch (_) {
    return null;
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const who = await userClient(req);
  if (who instanceof Response) return who;

  let body: { symbols?: string[]; force?: boolean } = {};
  try { body = await req.json(); } catch { /* empty body */ }

  let codes: string[];
  if (Array.isArray(body.symbols) && body.symbols.length > 0) {
    codes = body.symbols.map((s) => String(s).toUpperCase().trim().replace(/\.JK$/, ""));
  } else {
    const { data, error } = await who.db.from("investment_holdings").select("symbol").eq("exchange", "IDX");
    if (error) return json({ ok: false, error: error.message }, 500);
    codes = (data ?? []).map((r: { symbol: string }) => r.symbol);
  }
  codes = [...new Set(codes.filter((c) => /^[A-Z0-9]{1,12}$/.test(c)))].slice(0, 60);
  if (codes.length === 0) return json({ ok: true, quotes: [], missing: [] });

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });

  const { data: cached } = await admin.from("stock_quotes").select("*").in("symbol", codes.map((c) => `${c}.JK`));
  const bySym = new Map<string, Record<string, unknown>>((cached ?? []).map((q: Record<string, unknown>) => [q.symbol as string, q]));
  const now = Date.now();
  const stale = codes.filter((c) => {
    const q = bySym.get(`${c}.JK`);
    return body.force || !q || now - new Date(q.fetched_at as string).getTime() > FRESH_MS;
  });

  const missing: string[] = [];
  const fresh: Quote[] = [];
  for (let i = 0; i < stale.length; i += 6) {
    const batch = stale.slice(i, i + 6);
    const got = await Promise.all(batch.map((c) => quote(c)));
    got.forEach((q, k) => {
      if (q) fresh.push(q);
      else if (!bySym.has(`${batch[k]}.JK`)) missing.push(batch[k]);
    });
  }
  if (fresh.length > 0) {
    const rows = fresh.map((q) => ({ ...q, fetched_at: new Date().toISOString() }));
    const { error } = await admin.from("stock_quotes").upsert(rows, { onConflict: "symbol" });
    if (error) return json({ ok: false, error: error.message }, 500);
    for (const r of rows) bySym.set(r.symbol, r);
  }

  const quotes = codes.map((c) => bySym.get(`${c}.JK`)).filter(Boolean);
  return json({ ok: true, quotes, missing, refreshed: fresh.length });
});
