// Reads a receipt image/PDF the user uploaded to their own attachments folder
// and returns suggested fields. Nothing is saved here: the app shows the
// result for the user to review and confirm. Without ANTHROPIC_API_KEY it
// returns "not_connected".
import { aiConfig, callClaude, cors, json, userClient } from "../_shared/common.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const who = await userClient(req);
  if (who instanceof Response) return who;
  if (!aiConfig().connected) return json({ error: "not_connected" }, 503);
  const { db, userId } = who;

  let body: { path?: string; categories?: string[] } = {};
  try { body = await req.json(); } catch { /* */ }
  const path = body.path ?? "";
  if (!path.startsWith(`${userId}/`)) return json({ error: "forbidden" }, 403);

  const { data: file, error } = await db.storage.from("attachments").download(path);
  if (error || !file) return json({ error: "file_not_found" }, 404);
  const bytes = new Uint8Array(await file.arrayBuffer());
  if (bytes.length > 8 * 1024 * 1024) return json({ error: "file_too_large" }, 413);
  const ext = path.split(".").pop()?.toLowerCase() ?? "jpg";
  const media = ext === "png" ? "image/png" : ext === "webp" ? "image/webp" : ext === "pdf" ? "application/pdf" : "image/jpeg";
  const data = encodeBase64(bytes);
  const source = { type: "base64", media_type: media, data };
  const block = media === "application/pdf" ? { type: "document", source } : { type: "image", source };

  const cats = (body.categories ?? []).slice(0, 40).join(", ");
  const prompt =
    `Extract this receipt. Reply with ONE JSON object only, no prose:\n` +
    `{"merchant": string|null, "date": "YYYY-MM-DD"|null, "total": number|null, "currency": "ISO 4217 code"|null, ` +
    `"tax": number|null, "items": [{"name": string, "quantity": number|null, "price": number|null}], ` +
    `"category": one of [${cats}] or null, "confidence": "high"|"medium"|"low"}\n` +
    `Use null when a value is not visible. Do not guess the currency from the language alone; use symbols or codes on the receipt.`;

  const out = await callClaude({
    max_tokens: 1200,
    messages: [{ role: "user", content: [block, { type: "text", text: prompt }] }],
  });
  if ("error" in out) return json({ error: out.error }, out.status);
  const m = out.text.match(/\{[\s\S]*\}/);
  if (!m) return json({ error: "unreadable" }, 422);
  try {
    return json({ result: JSON.parse(m[0]) });
  } catch {
    return json({ error: "unreadable" }, 422);
  }
});
