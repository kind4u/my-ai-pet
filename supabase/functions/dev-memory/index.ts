import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import { isDeveloper } from "../_shared/dev.ts"

function iso(value: string | null): string | null {
  return value ? new Date(value).toISOString() : null
}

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
    const db = ctx.supabaseAdmin

    try {
      if (body.action === "list") {
        const [memories, conversations] = await Promise.all([
          db.from("pet_memories")
            .select("kind, content, happened_at, expires_at")
            .eq("user_id", userId)
            .order("happened_at", { ascending: false }),
          db.from("conversations")
            .select("id, started_at, updated_at, transcript")
            .eq("user_id", userId)
            .not("transcript", "is", null)
            .order("started_at", { ascending: false }),
        ])
        if (memories.error) throw memories.error
        if (conversations.error) throw conversations.error
        const rows = memories.data ?? []
        return Response.json({
          facts: rows.filter((m) => m.kind === "fact").map((m) => ({ content: m.content, happenedAt: iso(m.happened_at) })),
          events: rows.filter((m) => m.kind === "event").map((m) => ({
            content: m.content,
            happenedAt: iso(m.happened_at),
            expiresAt: iso(m.expires_at),
          })),
          pending: (conversations.data ?? []).map((c) => ({
            id: c.id,
            startedAt: iso(c.started_at),
            updatedAt: iso(c.updated_at),
            messages: Array.isArray(c.transcript) ? c.transcript.length : 0,
          })),
        })
      }

      if (body.action === "clear") {
        const [memories, conversations] = await Promise.all([
          db.from("pet_memories").delete().eq("user_id", userId),
          db.from("conversations").delete().eq("user_id", userId),
        ])
        if (memories.error) throw memories.error
        if (conversations.error) throw conversations.error
        return Response.json({ cleared: true })
      }

      return Response.json({ error: "invalid_request" }, { status: 400 })
    } catch (error) {
      console.error(error)
      return Response.json({ error: "internal" }, { status: 500 })
    }
  }),
}
