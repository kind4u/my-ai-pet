import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import { isDeveloper } from "../_shared/dev.ts"

// 입양 온보딩을 다시 시험하려고 내 펫·후보·기억·대화를 지움. 새로 입양할 때 기억을 지우는 규칙과 같음
export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    const userId = ctx.userClaims!.id
    if (!isDeveloper(userId)) {
      return Response.json({ error: "forbidden" }, { status: 403 })
    }
    if (req.method !== "POST") {
      return Response.json({ error: "method_not_allowed" }, { status: 405 })
    }

    for (const table of ["adoption_candidates", "pet_memories", "conversations", "pet_personas"]) {
      const { error } = await ctx.supabaseAdmin.from(table).delete().eq("user_id", userId)
      if (error) {
        console.error(table, error)
        return Response.json({ error: "internal" }, { status: 500 })
      }
    }
    return Response.json({ ok: true })
  }),
}
