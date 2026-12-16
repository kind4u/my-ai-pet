import { CLASSIFIER_PROMPT, REPLY_FORMAT_RULES, REPLY_JUDGE_PROMPT, SYSTEM_RULES, deflectionNotice } from "./prompts.ts"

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

export type Segment = { type: "dialogue" | "narration"; text: string }

export interface Reply {
  text: string
  segments: Segment[]
  content: unknown
  inputTokens: number
  outputTokens: number
}

const REPLY_SCHEMA = {
  type: "object",
  properties: {
    segments: {
      type: "array",
      items: {
        type: "object",
        properties: {
          type: { type: "string", enum: ["dialogue", "narration"] },
          text: { type: "string" },
        },
        required: ["type", "text"],
        additionalProperties: false,
      },
    },
  },
  required: ["segments"],
  additionalProperties: false,
}

function parseSegments(raw: string): Segment[] | null {
  try {
    const segments = JSON.parse(raw)?.segments
    if (!Array.isArray(segments)) return null
    return segments
      .filter((s) => (s?.type === "dialogue" || s?.type === "narration") && typeof s.text === "string")
      .map((s) => ({ type: s.type, text: s.text.trim() }))
      .filter((s) => s.text)
  } catch {
    return null
  }
}

// 검사기와 테스트 화면이 읽는 평문: 나레이션은 괄호로 감쌈
export function flatten(segments: Segment[]): string {
  return segments.map((s) => s.type === "narration" ? `(${s.text})` : s.text).join("\n")
}

// 이전 펫 답변은 JSON 문자열이라 평문으로 바꿔서 넘김
export function plainText(content: unknown): string {
  const text = textOf(content)
  const segments = parseSegments(text)
  return segments ? flatten(segments) : text
}

export async function send(messages: Message[], systemPrompt: string): Promise<Reply> {
  const json = await callClaude({
    model: CHAT_MODEL,
    max_tokens: 16000,
    system: systemPrompt + "\n\n" + REPLY_FORMAT_RULES + "\n\n" + SYSTEM_RULES,
    output_config: { effort: "low", format: { type: "json_schema", schema: REPLY_SCHEMA } },
    messages,
  })
  if (json.stop_reason === "refusal") throw new RefusedError()
  if (json.stop_reason !== "end_turn") throw new Error(`unexpected_stop:${json.stop_reason}`)
  const content = json.content ?? []
  const segments = parseSegments(textOf(content))
  if (!segments?.length) throw new Error("unreadable_reply")
  return {
    text: flatten(segments),
    segments,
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
      text: plainText(m.content),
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
