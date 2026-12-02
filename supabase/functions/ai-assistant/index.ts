// AI finance assistant. Reads ONLY the caller's own data (every query runs
// with the caller's token, so row-level security applies) and is read-only:
// it never writes to the database. Without ANTHROPIC_API_KEY it reports
// "not_connected" instead of inventing answers.
import { aiConfig, callClaude, cors, json, userClient } from "../_shared/common.ts";

function iso(d: Date) {
  return d.toISOString().slice(0, 10);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const who = await userClient(req);
  if (who instanceof Response) return who;
  if (!aiConfig().connected) return json({ error: "not_connected" }, 503);
  const { db } = who;

  let body: { messages?: { role: string; content: string }[]; language?: string } = {};
  try { body = await req.json(); } catch { /* */ }
  const messages = (body.messages ?? [])
    .filter((m) => (m.role === "user" || m.role === "assistant") && typeof m.content === "string")
    .slice(-12)
    .map((m) => ({ role: m.role, content: m.content.slice(0, 2000) }));
  if (messages.length === 0 || messages[messages.length - 1].role !== "user") {
    return json({ error: "bad_request" }, 400);
  }

  // ---- Build the context from the user's own records.
  const now = new Date();
  const today = iso(now);
  const m0 = iso(new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 1)));
  const m1 = iso(new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() - 1, 1)));
  const m1end = iso(new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 0)));

  const { data: profile } = await db.from("profiles").select("currency, full_name").single();
  const base = profile?.currency ?? "IDR";
  const { data: curList } = await db.rpc("report_currencies");
  const currencies: string[] = Array.from(new Set([base, ...((curList as string[]) ?? [])])).slice(0, 4);

  const perCurrency: Record<string, unknown> = {};
  for (const c of currencies) {
    const [thisMonth, lastMonth] = await Promise.all([
      db.rpc("financial_report", { p_currency: c, p_from: m0, p_to: today, p_bucket: "week" }),
      db.rpc("financial_report", { p_currency: c, p_from: m1, p_to: m1end, p_bucket: "week" }),
    ]);
    const pick = (r: any) => r ? {
      period: `${r.from}..${r.to}`,
      summary: r.summary,
      expense_by_category: (r.expense_by_category ?? []).slice(0, 8).map((x: any) => ({ category: x.name ?? "Uncategorized", total: x.total })),
      income_by_category: (r.income_by_category ?? []).slice(0, 5).map((x: any) => ({ category: x.name ?? "Uncategorized", total: x.total })),
      accounts: r.accounts,
      net_worth: r.net_worth,
    } : null;
    perCurrency[c] = { this_month: pick(thisMonth.data), last_month: pick(lastMonth.data) };
  }

  const [biggest, debts, groups, subs, budgets, goals] = await Promise.all([
    db.from("transactions").select("occurred_on, amount, currency, merchant, description, category:transaction_categories(name)")
      .eq("type", "expense").is("group_id", null).gte("occurred_on", m0).order("amount", { ascending: false }).limit(5),
    db.from("debt_balances").select("direction, counterparty, outstanding, currency, due_date, status").gt("outstanding", 0).limit(30),
    db.rpc("my_groups"),
    db.rpc("subscriptions_overview"),
    db.rpc("budgets_overview"),
    db.from("savings_goal_balances").select("name, target_amount, saved, currency, target_date, pct, monthly_needed").eq("is_archived", false),
  ]);

  const context = {
    today,
    base_currency: base,
    note: "Personal figures exclude transfers and group expenses. Group balances: positive my_net = others owe the user.",
    by_currency: perCurrency,
    biggest_expenses_this_month: biggest.data ?? [],
    personal_debts_open: debts.data ?? [],
    shared_groups: ((groups.data as any[]) ?? []).map((g) => ({ name: g.name, currency: g.currency, my_net: g.my_net })),
    subscriptions: subs.data ?? null,
    budgets: ((budgets.data as any)?.budgets ?? []).map((b: any) => ({
      name: b.name ?? b.category_name ?? "All expenses", amount: b.amount, spent: b.spent, currency: b.currency,
      pct: b.pct, alert: b.alert, period: `${b.period_start ?? ""}..${b.period_end ?? ""}`, state: b.state,
    })),
    savings_goals: goals.data ?? [],
  };

  const lang = body.language === "id" ? "Indonesian" : "the user's language";
  const system =
    `You are the NUSFIN finance assistant. Answer ONLY using the JSON data below, which is the signed-in user's own records.\n` +
    `Rules:\n- Never invent numbers. If something is not in the data, say you don't have it.\n` +
    `- Keep currencies separate; never add amounts in different currencies unless you clearly label a conversion as an estimate.\n` +
    `- Any projection (e.g. "how much can I save") must be labelled as an estimate and show the basis.\n` +
    `- You cannot create, edit or delete records. If the user wants a change, tell them where in the app to do it.\n` +
    `- Be brief and concrete. Reply in ${lang}.\n\nDATA:\n${JSON.stringify(context)}`;

  const out = await callClaude({ max_tokens: 900, system, messages });
  if ("error" in out) return json({ error: out.error }, out.status);
  return json({ reply: out.text });
});
