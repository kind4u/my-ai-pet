// deno-lint-ignore no-explicit-any
type Db = any

export type MoodEventKind = "visit" | "chat"

export interface MoodState {
  mood: number
  absenceDelta: number
}

export async function applyMoodEvent(db: Db, userId: string, kind: MoodEventKind): Promise<MoodState> {
  const { data, error } = await db.rpc("apply_mood_event", { p_user_id: userId, p_kind: kind })
  if (error) throw error
  const row = data?.[0]
  if (typeof row?.mood !== "number") throw new Error("apply_mood_event returned no row")
  return { mood: row.mood, absenceDelta: row.absence_delta ?? 0 }
}
