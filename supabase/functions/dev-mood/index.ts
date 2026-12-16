import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import { isDeveloper } from "../_shared/dev.ts"

export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    const userId = ctx.userClaims!.id
    if (!isDeveloper(userId)) {
      return Response.json({ error: "forbidden" }, { status: 403 })
    }
    if (req.method !== "POST") {
      return Response.json({ error: "method_not_allowed" }, { status: 405 })
    }

    let body: Record<string, unknown>
    try {
      body = await req.json()
    } catch {
      return Response.json({ error: "invalid_json" }, { status: 400 })
    }
    const mood = body.mood
    if (typeof mood !== "number" || !Number.isInteger(mood) || mood < 0 || mood > 100) {
      return Response.json({ error: "invalid_request" }, { status: 400 })
    }

    const { error } = await ctx.supabaseAdmin
      .from("pet_states")
      .upsert({ user_id: userId, mood, last_active_at: new Date().toISOString() })
    if (error) {
      console.error(error)
      return Response.json({ error: "internal" }, { status: 500 })
    }
    return Response.json({ mood, absenceDelta: 0 })
  }),
}
