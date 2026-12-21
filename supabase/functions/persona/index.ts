import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import { loadCatalog } from "../_shared/catalog.ts"
import { loadCandidates, loadPersona, updateProfile } from "../_shared/personas.ts"
import { parseProfile } from "../_shared/prompts.ts"

export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    const userId = ctx.userClaims!.id
    const db = ctx.supabaseAdmin

    try {
      if (req.method === "GET") {
        const [persona, catalog] = await Promise.all([loadPersona(db, userId), loadCatalog(db)])
        // 온보딩 중에 앱을 다시 열면 뽑아 둔 후보부터 보여 주도록 함께 줌
        const candidates = persona ? [] : await loadCandidates(db, userId)
        return Response.json({ persona, catalog, candidates })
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
        // 견종·성격·나이는 입양으로만 정해지고 여기서는 바꾸지 않음
        if (!await updateProfile(db, userId, parseProfile(body))) {
          return Response.json({ error: "no_persona" }, { status: 404 })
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
