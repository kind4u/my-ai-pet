import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import { loadCatalog } from "../_shared/catalog.ts"
import { UnknownCodeError, loadPersona, savePersona } from "../_shared/personas.ts"
import { parsePersona } from "../_shared/prompts.ts"

export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    const userId = ctx.userClaims!.id
    const db = ctx.supabaseAdmin

    try {
      if (req.method === "GET") {
        // 온보딩에서도 성격·견종 목록이 필요해서 페르소나가 없어도 catalog는 항상 줌
        const [persona, catalog] = await Promise.all([loadPersona(db, userId), loadCatalog(db)])
        return Response.json({ persona, catalog })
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
        try {
          await savePersona(db, userId, parsePersona(body))
        } catch (error) {
          if (error instanceof UnknownCodeError) {
            return Response.json({ error: "unknown_code" }, { status: 400 })
          }
          throw error
        }
        return Response.json({ persona: await loadPersona(db, userId) })
      }

      return Response.json({ error: "method_not_allowed" }, { status: 405 })
    } catch (error) {
      console.error(error)
      return Response.json({ error: "internal" }, { status: 500 })
    }
  }),
}
