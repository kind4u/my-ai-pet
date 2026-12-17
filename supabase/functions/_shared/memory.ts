import { CHAT_MODEL, callClaude, textOf } from "./claude.ts"
import { MEMORY_PROMPT, momentLabel } from "./prompts.ts"

// deno-lint-ignore no-explicit-any
type Db = any

type TranscriptMessage = { role: "user" | "assistant"; text: string }

interface PendingConversation {
  id: string
  started_at: string
  transcript: TranscriptMessage[]
}

const EVENTS_PER_CONVERSATION = 5
const FACT_LIMIT = 15
const ITEM_LENGTH = 200
const MESSAGES_PER_CONVERSATION = 80
const MESSAGE_LENGTH = 500

const MEMORY_SCHEMA = {
  type: "object",
  properties: {
    events: {
      type: "array",
      items: {
        type: "object",
        properties: {
          conversation: { type: "integer" },
          text: { type: "string" },
        },
        required: ["conversation", "text"],
        additionalProperties: false,
      },
    },
    facts: { type: "array", items: { type: "string" } },
  },
  required: ["events", "facts"],
  additionalProperties: false,
}

function clip(text: string, length: number): string {
  return Array.from(text.trim()).slice(0, length).join("")
}

async function loadFacts(db: Db, userId: string): Promise<string[]> {
  const { data, error } = await db.from("pet_memories")
    .select("content")
    .eq("user_id", userId)
    .eq("kind", "fact")
    .order("id")
  if (error) throw error
  return (data ?? []).map((row: { content: string }) => row.content)
}

/** 요약할 대화가 없거나 다른 요약이 진행 중이면 0을 돌려줌 */
export async function summarizePending(
  db: Db,
  userId: string,
  timeZone: string,
  excludeConversationId: string | null = null,
): Promise<number> {
  const { data, error } = await db.rpc("claim_pending_conversations", {
    p_user_id: userId,
    p_exclude_id: excludeConversationId,
  })
  if (error) throw error
  // 긴 대화는 앞부분만 요약하고 나머지는 원문으로 남겨 다음 요약에서 이어서 처리
  const pending: PendingConversation[] = (data ?? [])
    .filter((row: PendingConversation) => Array.isArray(row.transcript) && row.transcript.length > 0)
    .sort((a: PendingConversation, b: PendingConversation) => a.started_at.localeCompare(b.started_at))
    .map((row: PendingConversation) => ({ ...row, transcript: row.transcript.slice(0, MESSAGES_PER_CONVERSATION) }))
  if (!pending.length) return 0

  try {
    const existingFacts = await loadFacts(db, userId)
    const input = {
      existing_facts: existingFacts,
      conversations: pending.map((conversation, index) => ({
        conversation: index,
        started_at: momentLabel(new Date(conversation.started_at), timeZone),
        messages: conversation.transcript.map((m) => ({
          speaker: m.role === "user" ? "user" : "pet",
          text: clip(String(m.text ?? ""), MESSAGE_LENGTH),
        })),
      })),
    }
    const json = await callClaude({
      model: CHAT_MODEL,
      max_tokens: 4096,
      system: MEMORY_PROMPT,
      output_config: { effort: "low", format: { type: "json_schema", schema: MEMORY_SCHEMA } },
      messages: [{ role: "user", content: JSON.stringify(input, null, 2) }],
    })

    let events: { conversation_id: string; text: string }[] = []
    let facts: string[] | null = null

    // 거절된 대화는 기억 없이 원문만 지움: 남겨 두면 앱을 열 때마다 다시 거절됨
    if (json.stop_reason !== "refusal") {
      if (json.stop_reason !== "end_turn") throw new Error(`unexpected_stop:${json.stop_reason}`)
      const result = JSON.parse(textOf(json.content))
      const perConversation = new Map<number, number>()
      events = (Array.isArray(result?.events) ? result.events : [])
        .flatMap((event: { conversation?: unknown; text?: unknown }) => {
          const index = event?.conversation
          if (typeof index !== "number" || !pending[index] || typeof event.text !== "string") return []
          const text = clip(event.text, ITEM_LENGTH)
          const count = perConversation.get(index) ?? 0
          if (!text || count >= EVENTS_PER_CONVERSATION) return []
          perConversation.set(index, count + 1)
          return [{ conversation_id: pending[index].id, text }]
        })
      const merged = (Array.isArray(result?.facts) ? result.facts : [])
        .filter((fact: unknown): fact is string => typeof fact === "string")
        .map((fact: string) => clip(fact, ITEM_LENGTH))
        .filter(Boolean)
        .slice(0, FACT_LIMIT)
      // 기존 사실이 있는데 빈 목록이 오면 실수로 보고 그대로 둠
      facts = merged.length || !existingFacts.length ? merged : null
    }

    const { error: storeError } = await db.rpc("store_memories", {
      p_user_id: userId,
      p_conversations: pending.map((c) => ({ id: c.id, count: c.transcript.length })),
      p_events: events,
      p_facts: facts,
    })
    if (storeError) throw storeError
    return pending.length
  } catch (error) {
    await db.rpc("release_conversations", { p_user_id: userId, p_ids: pending.map((c) => c.id) })
    throw error
  }
}
