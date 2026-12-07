// Ask GuardUp: answers an admin's question. Read-only. Nothing is stored.
//
// Body: { message, history?: [{ role: "user" | "model", text }], today?: "YYYY-MM-DD",
//         refine?: true }  (refine skips the preset answers and asks Gemini)
// Reply: { text, blocks, source }  (see _shared/assistant/answer.ts)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

import { answer } from "../_shared/assistant/answer.ts";
import type { Turn } from "../_shared/assistant/gemini.ts";
import { authorizeSystemOrAdmin, INTERNAL_SECRET_HEADER } from "../_shared/auth.ts";
import { corsHeaders, json } from "../_shared/http.ts";

const MAX_MESSAGE = 1000;
const MAX_TURN = 2000;
const MAX_HISTORY = 10;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

  // Only a signed-in admin: the lookups run as that user, so system calls are refused.
  if (req.headers.get(INTERNAL_SECRET_HEADER)) return json({ error: "Admin session required" }, 401);
  const auth = await authorizeSystemOrAdmin(req, url, serviceKey);
  if (!auth.authorized) return json({ error: auth.error }, auth.status ?? 401);

  const body = await req.json().catch(() => null);
  const message = typeof body?.message === "string" ? body.message.trim() : "";
  if (!message || message.length > MAX_MESSAGE) {
    return json({ error: `message must be 1-${MAX_MESSAGE} characters` }, 400);
  }
  const history: Turn[] = (Array.isArray(body.history) ? body.history : [])
    .filter((t: Turn) => (t?.role === "user" || t?.role === "model") && typeof t.text === "string")
    .slice(-MAX_HISTORY)
    .map((t: Turn) => ({ role: t.role, text: t.text.slice(0, MAX_TURN) }));
  const today = /^\d{4}-\d{2}-\d{2}$/.test(body.today ?? "") && !isNaN(Date.parse(body.today))
    ? body.today
    : new Date().toISOString().slice(0, 10);

  const asAdmin = createClient(url, anonKey, {
    global: { headers: { Authorization: req.headers.get("Authorization")! } },
  });

  return json({
    ...(await answer({
      client: asAdmin,
      message,
      history,
      today,
      skipPresets: body.refine === true,
      // The service role is used for this one read only.
      loadConfig: async () => {
        const { data, error } = await createClient(url, serviceKey).rpc("read_assistant_secret");
        if (error) throw new Error(error.message);
        return data ? { apiKey: data.api_key, model: data.model } : null;
      },
    })),
  });
});
