// Tells the app whether an AI provider is configured. Never returns the key.
import { aiConfig, cors, json, userClient } from "../_shared/common.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const who = await userClient(req);
  if (who instanceof Response) return who;
  const { connected, model } = aiConfig();
  return json({ connected, provider: connected ? "anthropic" : null, model: connected ? model : null });
});
