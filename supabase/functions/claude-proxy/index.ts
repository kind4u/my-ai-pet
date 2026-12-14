import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"

const ALLOWED_MODELS = new Set(["claude-haiku-5-5", "claude-sonnet-5-5"])
const MAX_TOKENS_LIMIT = 16000

export default {
  fetch: withSupabase({ auth: "user" }, async (req) => {
    if (req.method !== "POST") {
      return Response.json({ error: "method_not_allowed" }, { status: 405 })
    }

    let body: Record<string, unknown>
    try {
      body = await req.json()
    } catch {
      return Response.json({ error: "invalid_json" }, { status: 400 })
    }

    if (typeof body.model !== "string" || !ALLOWED_MODELS.has(body.model)) {
      return Response.json({ error: "model_not_allowed" }, { status: 400 })
    }
    if (typeof body.max_tokens !== "number" || body.max_tokens > MAX_TOKENS_LIMIT) {
      body.max_tokens = MAX_TOKENS_LIMIT
    }
    delete body.stream

    const upstream = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: {
        "content-type": "application/json",
        "x-api-key": Deno.env.get("ANTHROPIC_API_KEY") ?? "",
        "anthropic-version": "2026-10-21",
      },
      body: JSON.stringify(body),
    })

    return new Response(upstream.body, {
      status: upstream.status,
      headers: { "content-type": "application/json" },
    })
  }),
}
