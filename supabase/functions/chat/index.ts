import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import { type Message, RefusedError, UpstreamError, deflect, isPetTopic, isSafe, plainText, send } from "../_shared/claude.ts"
import { loadCatalog } from "../_shared/catalog.ts"
import { loadMemories, summarizePending } from "../_shared/memory.ts"
import { applyMoodEvent } from "../_shared/mood.ts"
import { loadPersona } from "../_shared/personas.ts"
import { parseSituation, personaPrompt } from "../_shared/prompts.ts"

const CLASSIFIER_CONTEXT = 6
const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

function parseHistory(raw: unknown): Message[] | null {
  if (!Array.isArray(raw)) return null
  const messages: Message[] = []
  for (const item of raw) {
    if (item?.role !== "user" && item?.role !== "assistant") return null
    if (typeof item.content !== "string" && !Array.isArray(item.content)) return null
    messages.push({ role: item.role, content: item.content })
  }
  return messages
}

export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    if (req.method !== "POST") {
      return Response.json({ error: "method_not_allowed" }, { status: 405 })
    }

    let body: Record<string, unknown>
    try {
      body = await req.json()
    } catch {
      return Response.json({ error: "invalid_json" }, { status: 400 })
    }

    const message = typeof body.message === "string" ? body.message.trim() : ""
    const history = parseHistory(body.history ?? [])
    if (!message || !history) {
      return Response.json({ error: "invalid_request" }, { status: 400 })
    }
    const situation = parseSituation(body.situation)
    const conversationId = typeof body.conversationId === "string" && UUID_PATTERN.test(body.conversationId)
      ? body.conversationId.toLowerCase()
      : null

    const userId = ctx.userClaims!.id
    const db = ctx.supabaseAdmin
    const recordStrike = async () => {
      const { error } = await db.rpc("record_strike", { p_user_id: userId })
      if (error) throw error
    }

    try {
      // 스플래시에서 요약하지 못한 지난 대화가 있으면 새 대화의 첫 메시지에서 정리
      if (history.length === 0) {
        await summarizePending(db, userId, situation.timeZone, conversationId).catch((error) => {
          console.error("summarize_pending", error)
        })
      }

      const [{ data: status, error }, persona, catalog, memories] = await Promise.all([
        db.rpc("strike_status", { p_user_id: userId }),
        loadPersona(db, userId),
        loadCatalog(db),
        loadMemories(db, userId).catch((error) => {
          console.error("load_memories", error)
          return undefined
        }),
      ])
      if (error) throw error
      if (!persona) {
        return Response.json({ kind: "needsPersona" })
      }
      const systemPrompt = personaPrompt(persona, catalog, situation, memories)
      const cooldownSeconds: number = status?.[0]?.cooldown_seconds ?? 0
      const watching: boolean = status?.[0]?.watching ?? false

      if (cooldownSeconds > 0) {
        return Response.json({ kind: "cooldown", cooldownSeconds })
      }

      if (!(await isPetTopic(message, history.slice(-CLASSIFIER_CONTEXT)))) {
        await recordStrike()
        const reply = await deflect(message, history, systemPrompt).catch(() => null)
        if (!reply?.text) {
          return Response.json({ kind: "offTopicFallback", reason: "generationFailed" })
        }
        if (!(await isSafe(message, reply.text))) {
          return Response.json({ kind: "offTopicFallback", reason: "leaked" })
        }
        return Response.json({ kind: "deflected", segments: reply.segments })
      }

      const reply = await send([...history, { role: "user", content: message }], systemPrompt)

      if (watching && !(await isSafe(message, reply.text))) {
        await recordStrike()
        return Response.json({ kind: "leakFallback" })
      }

      const saveConversation = async () => {
        if (!conversationId) return
        const transcript = [...history, { role: "user", content: message }, { role: "assistant", content: reply.content }]
          .map((m) => ({ role: m.role, text: plainText(m.content) }))
        const { data: saved, error } = await db.rpc("save_conversation", {
          p_user_id: userId,
          p_id: conversationId,
          p_started_at: situation.startedAt.toISOString(),
          p_transcript: transcript,
        })
        if (error) throw error
        if (!saved) console.error("save_conversation", "conversation owned by another user", conversationId)
      }

      const [mood] = await Promise.all([
        applyMoodEvent(db, userId, "chat").catch((error) => {
          console.error("apply_mood_event", error)
          return null
        }),
        saveConversation().catch((error) => console.error("save_conversation", error)),
      ])

      return Response.json({
        kind: "reply",
        segments: reply.segments,
        content: reply.content,
        inputTokens: reply.inputTokens,
        outputTokens: reply.outputTokens,
        watching,
        mood: mood?.mood ?? null,
      })
    } catch (error) {
      if (error instanceof RefusedError) {
        return Response.json({ kind: "refused" })
      }
      if (error instanceof UpstreamError) {
        console.error("anthropic", error.status, error.body)
        return Response.json({ error: "upstream", status: error.status }, { status: 502 })
      }
      console.error(error)
      return Response.json({ error: "internal" }, { status: 500 })
    }
  }),
}
