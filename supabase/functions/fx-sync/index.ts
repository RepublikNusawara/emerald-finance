// Pulls daily reference rates (European Central Bank, via Frankfurter) into
// public.exchange_rates. Any signed-in user may trigger it; it only ever adds
// market rates it does not have yet, so repeated calls are cheap and safe.
import { createClient } from "npm:@supabase/supabase-js@2";
import { cors, json, userClient } from "../_shared/common.ts";

const SOURCES = ["https://api.frankfurter.dev/v1", "https://api.frankfurter.app"];

async function fetchRates(path: string): Promise<any> {
  let last = "";
  for (const base of SOURCES) {
    try {
      const r = await fetch(`${base}${path}`);
      if (r.ok) return await r.json();
      last = `${r.status}`;
    } catch (e) {
      last = String(e);
    }
  }
  throw new Error(`Rate source unavailable (${last})`);
}

function iso(d: Date) {
  return d.toISOString().slice(0, 10);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const who = await userClient(req);
  if (who instanceof Response) return who;

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });

  let body: { since?: string } = {};
  try { body = await req.json(); } catch { /* empty body */ }

  const { data: last } = await admin
    .from("exchange_rates").select("rate_date").eq("source", "ecb")
    .order("rate_date", { ascending: false }).limit(1);
  const lastDate: string | null = last?.[0]?.rate_date ?? null;

  // Start after what we have; first run back-fills ~13 months of history.
  const start = new Date();
  start.setUTCDate(start.getUTCDate() - 400);
  let from = body.since ?? (lastDate ? lastDate : iso(start));
  const today = iso(new Date());
  if (lastDate && lastDate >= today && !body.since) {
    return json({ ok: true, inserted: 0, latest: lastDate });
  }

  let payload: any;
  try {
    payload = await fetchRates(`/${from}..${today}`);
  } catch (e) {
    return json({ ok: false, error: String(e) }, 502);
  }
  const byDate: Record<string, Record<string, number>> = payload.rates ?? {};
  const dates = Object.keys(byDate);
  if (dates.length === 0) return json({ ok: true, inserted: 0, latest: lastDate });

  const { data: have } = await admin
    .from("exchange_rates").select("rate_date").eq("source", "ecb").in("rate_date", dates);
  const existing = new Set((have ?? []).map((r: { rate_date: string }) => r.rate_date));

  const rows: Record<string, unknown>[] = [];
  for (const d of dates) {
    if (existing.has(d)) continue;
    for (const [quote, rate] of Object.entries(byDate[d])) {
      if (quote === "EUR" || !(rate > 0)) continue;
      rows.push({ base: "EUR", quote, rate, rate_date: d, source: "ecb", user_id: null });
    }
  }
  for (let i = 0; i < rows.length; i += 1000) {
    const { error } = await admin.from("exchange_rates").insert(rows.slice(i, i + 1000));
    if (error) return json({ ok: false, error: error.message }, 500);
  }
  return json({ ok: true, inserted: rows.length, days: dates.length - existing.size, latest: dates.sort().at(-1) });
});
