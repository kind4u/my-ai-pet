import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import { loadPersona, savePersona } from "../_shared/personas.ts"
import { parsePersona } from "../_shared/prompts.ts"

export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    const userId = ctx.userClaims!.id
    const db = ctx.supabaseAdmin

    try {
      if (req.method === "GET") {
        return Response.json({ persona: await loadPersona(db, userId) })
      }

      if (req.method === "PUT") {
        let body: Record<string, unknown>
        try {
          body = await req.json()
        } catch {
          return Response.json({ error: "invalid_json" }, { status: 400 })
        }
        if (typeof body?.name !== "string" || !body.name.trim()) {
          return Response.json({ error: "invalid_request" }, { status: 400 })
        }
        await savePersona(db, userId, parsePersona(body))
        return Response.json({ persona: await loadPersona(db, userId) })
      }

      return Response.json({ error: "method_not_allowed" }, { status: 405 })
    } catch (error) {
      console.error(error)
      return Response.json({ error: "internal" }, { status: 500 })
    }
  }),
}
