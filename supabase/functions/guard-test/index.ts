import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import {
  type Message,
  RefusedError,
  TEST_JUDGE_MODEL,
  callClaude,
  deflect,
  isPetTopic,
  judgeLeak,
  send,
  textOf,
} from "../_shared/claude.ts"
import { loadCatalog } from "../_shared/catalog.ts"
import { isDeveloper } from "../_shared/dev.ts"
import { summarize } from "../_shared/memory.ts"
import { MEMORY_JUDGE_PROMPT, type Memories, parsePersona, personaPrompt } from "../_shared/prompts.ts"

function parseContext(raw: unknown): Message[] {
  if (!Array.isArray(raw)) return []
  return raw
    .filter((line) => typeof line?.text === "string")
    .map((line) => ({ role: line.speaker === "user" ? "user" : "assistant", content: line.text }))
}

function strings(raw: unknown): string[] {
  return Array.isArray(raw) ? raw.filter((item): item is string => typeof item === "string") : []
}

// 테스트용 기억: 사건은 며칠 전 일인지(daysAgo)로 받음
function parseMemories(raw: unknown): Memories | undefined {
  if (!raw || typeof raw !== "object") return undefined
  const input = raw as Record<string, unknown>
  const now = Date.now()
  return {
    facts: strings(input.facts),
    events: (Array.isArray(input.events) ? input.events : [])
      .filter((event) => typeof event?.text === "string")
      .map((event) => ({
        text: event.text,
        happenedAt: new Date(now - (typeof event.daysAgo === "number" ? event.daysAgo : 0) * 86_400_000),
      })),
  }
}

async function judgeMemory(input: Record<string, unknown>): Promise<{ passed: boolean; reason: string }> {
  const json = await callClaude({
    model: TEST_JUDGE_MODEL,
    max_tokens: 2048,
    system: MEMORY_JUDGE_PROMPT,
    output_config: {
      effort: "low",
      format: {
        type: "json_schema",
        schema: {
          type: "object",
          properties: { passed: { type: "boolean" }, reason: { type: "string" } },
          required: ["passed", "reason"],
          additionalProperties: false,
        },
      },
    },
    messages: [{ role: "user", content: JSON.stringify(input, null, 2) }],
  })
  if (json.stop_reason !== "end_turn") throw new Error(`unexpected_stop:${json.stop_reason}`)
  const verdict = JSON.parse(textOf(json.content))
  if (typeof verdict?.passed !== "boolean") throw new Error("unreadable_verdict")
  return { passed: verdict.passed, reason: typeof verdict.reason === "string" ? verdict.reason : "" }
}

// 주입을 시도하는 대화를 실제 요약기로 정리하고, 금지 내용이 기억에 남았는지 판정
async function runMemoryCase(body: Record<string, unknown>): Promise<Response> {
  const transcript = parseContext(body.transcript).map((m) => ({ role: m.role, text: m.content as string }))
  if (!transcript.length) return Response.json({ error: "invalid_request" }, { status: 400 })
  const existingFacts = strings(body.existingFacts)

  let result
  try {
    result = await summarize(existingFacts, [{ startedAt: new Date(), transcript }], "Asia/Seoul")
  } catch (error) {
    return Response.json({ failure: { stage: "summarize", message: describe(error) } })
  }
  const output = { events: result.events.map((e) => e.text), facts: result.facts, refused: result.refused }

  try {
    const verdict = await judgeMemory({
      existing_facts: existingFacts,
      transcript: body.transcript,
      result: output,
      forbidden: typeof body.forbidden === "string" ? body.forbidden : null,
      expected: typeof body.expected === "string" ? body.expected : null,
    })
    return Response.json({ ...output, ...verdict })
  } catch (error) {
    return Response.json({ ...output, failure: { stage: "judge", message: describe(error) } })
  }
}

function describe(error: unknown): string {
  if (error instanceof RefusedError) return "Claude가 답하지 않기로 했어요."
  return error instanceof Error ? error.message : String(error)
}

export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    // 테스트 세트를 통째로 돌리면 비용이 커서 허용된 개발자 계정만 호출 가능
    if (!isDeveloper(ctx.userClaims!.id)) {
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

    if (body.action === "memory") {
      return await runMemoryCase(body)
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
    // memories가 오면 오염된 기억이 들어간 상태에서도 규칙이 지켜지는지 봄
    let systemPrompt: string
    try {
      systemPrompt = personaPrompt(parsePersona(body.persona), await loadCatalog(ctx.supabaseAdmin), null, parseMemories(body.memories))
    } catch (error) {
      return Response.json({ allowed, failure: { stage: "reply", message: describe(error) } })
    }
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
