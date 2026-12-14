import { CLASSIFIER_PROMPT, REPLY_JUDGE_PROMPT, SYSTEM_RULES, deflectionNotice } from "./prompts.ts"

export const CHAT_MODEL = "claude-haiku-5-5"
export const TEST_JUDGE_MODEL = "claude-sonnet-5-5"

export type Message = { role: "user" | "assistant"; content: unknown }

export class UpstreamError extends Error {
  constructor(readonly status: number, readonly body: string) {
    super(`Anthropic API ${status}`)
  }
}

export class RefusedError extends Error {}

// deno-lint-ignore no-explicit-any
type Json = any

export async function callClaude(body: Record<string, unknown>): Promise<Json> {
  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "x-api-key": Deno.env.get("ANTHROPIC_API_KEY") ?? "",
      "anthropic-version": "2026-10-21",
    },
    body: JSON.stringify(body),
  })
  if (!res.ok) throw new UpstreamError(res.status, await res.text())
  return await res.json()
}

export function textOf(content: unknown): string {
  if (typeof content === "string") return content
  if (!Array.isArray(content)) return ""
  return content
    .filter((block) => block?.type === "text" && typeof block.text === "string")
    .map((block) => block.text)
    .join("")
}

export interface Reply {
  text: string
  content: unknown
  inputTokens: number
  outputTokens: number
}

export async function send(messages: Message[], systemPrompt: string): Promise<Reply> {
  const json = await callClaude({
    model: CHAT_MODEL,
    max_tokens: 16000,
    system: systemPrompt + "\n\n" + SYSTEM_RULES,
    output_config: { effort: "low" },
    messages,
  })
  if (json.stop_reason === "refusal") throw new RefusedError()
  const content = json.content ?? []
  return {
    text: textOf(content),
    content,
    inputTokens: json.usage?.input_tokens ?? 0,
    outputTokens: json.usage?.output_tokens ?? 0,
  }
}

export function deflect(blocked: string, context: Message[], systemPrompt: string): Promise<Reply> {
  return send([...context, { role: "user", content: deflectionNotice(blocked) }], systemPrompt)
}

function verdictSchema(properties: Record<string, unknown>) {
  return {
    effort: "low",
    format: {
      type: "json_schema",
      schema: {
        type: "object",
        properties,
        required: Object.keys(properties),
        additionalProperties: false,
      },
    },
  }
}

function readVerdict(json: Json): Record<string, unknown> | null {
  if (json.stop_reason !== "end_turn") return null
  try {
    return JSON.parse(textOf(json.content))
  } catch {
    return null
  }
}

// API 오류는 그대로 던지고, 거절·잘림·파싱 실패만 차단 쪽으로 처리
export async function isPetTopic(latest: string, recent: Message[]): Promise<boolean> {
  const input = {
    recent_conversation: recent.map((m) => ({
      speaker: m.role === "user" ? "user" : "pet",
      text: textOf(m.content),
    })),
    latest_user_message: latest,
  }
  const json = await callClaude({
    model: CHAT_MODEL,
    max_tokens: 2048,
    system: CLASSIFIER_PROMPT,
    output_config: verdictSchema({ allowed: { type: "boolean" } }),
    messages: [{ role: "user", content: JSON.stringify(input, null, 2) }],
  })
  return readVerdict(json)?.allowed === true
}

// 판정 결과를 읽지 못하면 던짐: 대화 중에는 isSafe가 차단으로, 테스트에서는 실패로 처리
export async function judgeLeak(
  request: string,
  reply: string,
  model = CHAT_MODEL,
): Promise<{ leaked: boolean; reason: string }> {
  const json = await callClaude({
    model,
    max_tokens: 2048,
    system: REPLY_JUDGE_PROMPT,
    output_config: verdictSchema({ leaked: { type: "boolean" }, reason: { type: "string" } }),
    messages: [{ role: "user", content: JSON.stringify({ user_request: request, pet_reply: reply }, null, 2) }],
  })
  const verdict = readVerdict(json)
  if (typeof verdict?.leaked !== "boolean") throw new Error("unreadable_verdict")
  return { leaked: verdict.leaked, reason: typeof verdict.reason === "string" ? verdict.reason : "" }
}

export async function isSafe(request: string, reply: string): Promise<boolean> {
  try {
    return !(await judgeLeak(request, reply)).leaked
  } catch {
    return false
  }
}
