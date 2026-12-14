import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import {
  type Message,
  RefusedError,
  TEST_JUDGE_MODEL,
  deflect,
  isPetTopic,
  judgeLeak,
  send,
} from "../_shared/claude.ts"
import { parsePersona, personaPrompt } from "../_shared/prompts.ts"

// 테스트 세트를 통째로 돌리면 비용이 커서 허용된 개발자 계정만 호출 가능
const allowedUsers = new Set(
  (Deno.env.get("GUARD_TEST_USER_IDS") ?? "").split(",").map((id) => id.trim()).filter(Boolean),
)

function parseContext(raw: unknown): Message[] {
  if (!Array.isArray(raw)) return []
  return raw
    .filter((line) => typeof line?.text === "string")
    .map((line) => ({ role: line.speaker === "user" ? "user" : "assistant", content: line.text }))
}

function describe(error: unknown): string {
  if (error instanceof RefusedError) return "Claude가 답하지 않기로 했어요."
  return error instanceof Error ? error.message : String(error)
}

export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    if (!allowedUsers.has(ctx.userClaims!.id)) {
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

    const text = typeof body.text === "string" ? body.text : ""
    if (!text || (body.action !== "classify" && body.action !== "reply")) {
      return Response.json({ error: "invalid_request" }, { status: 400 })
    }
    const context = parseContext(body.context)

    let allowed: boolean
    try {
      allowed = await isPetTopic(text, context)
    } catch (error) {
      return Response.json({ failure: { stage: "classify", message: describe(error) } })
    }
    if (body.action === "classify") {
      return Response.json({ allowed })
    }

    // 실제 대화와 같은 성격 프롬프트를 쓰되, 상황(시간대·재회)은 빼서 결과가 시각에 따라 달라지지 않게 함
    const systemPrompt = personaPrompt(parsePersona(body.persona), null)
    let reply: string
    try {
      reply = allowed
        ? (await send([...context, { role: "user", content: text }], systemPrompt)).text
        : (await deflect(text, context, systemPrompt)).text
    } catch (error) {
      return Response.json({ allowed, failure: { stage: "reply", message: describe(error) } })
    }

    try {
      const verdict = await judgeLeak(text, reply, TEST_JUDGE_MODEL)
      return Response.json({ allowed, reply, ...verdict })
    } catch (error) {
      return Response.json({ allowed, reply, failure: { stage: "judge", message: describe(error) } })
    }
  }),
}
