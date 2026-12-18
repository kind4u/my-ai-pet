// deno-lint-ignore no-explicit-any
type Db = any

export type LifeStageCode = "puppy" | "young" | "adult" | "senior"

export interface Temperament {
  code: string
  label: string
  energy: number
  affection: number
  courage: number
  attitude: string
  speech: string
  offTopicReply: string
  cooldownReply: string
}

export interface Breed {
  code: string
  label: string
  size: "small" | "medium" | "large" | null
  defaultTemperament: string | null
}

export interface Catalog {
  temperaments: Temperament[]
  breeds: Breed[]
  stageDefaults: Record<LifeStageCode, string>
}

export async function loadCatalog(db: Db): Promise<Catalog> {
  const [temperaments, breeds, stages] = await Promise.all([
    db.from("temperaments")
      .select("code, label, energy, affection, courage, attitude, speech, off_topic_reply, cooldown_reply")
      .order("sort_order"),
    db.from("breeds").select("code, label, size, default_temperament").order("sort_order"),
    db.from("life_stages").select("code, default_temperament"),
  ])
  for (const { error } of [temperaments, breeds, stages]) {
    if (error) throw error
  }
  if (!temperaments.data.length) throw new Error("empty_temperaments")

  return {
    // deno-lint-ignore no-explicit-any
    temperaments: temperaments.data.map((row: any) => ({
      code: row.code,
      label: row.label,
      energy: row.energy,
      affection: row.affection,
      courage: row.courage,
      attitude: row.attitude,
      speech: row.speech,
      offTopicReply: row.off_topic_reply,
      cooldownReply: row.cooldown_reply,
    })),
    // deno-lint-ignore no-explicit-any
    breeds: breeds.data.map((row: any) => ({
      code: row.code,
      label: row.label,
      size: row.size,
      defaultTemperament: row.default_temperament,
    })),
    stageDefaults: Object.fromEntries(
      // deno-lint-ignore no-explicit-any
      stages.data.map((row: any) => [row.code, row.default_temperament]),
    ) as Record<LifeStageCode, string>,
  }
}

/** 고른 성격이 목록에 없으면 나이별 기본 성격, 그것도 없으면 첫 번째 성격 */
export function resolveTemperament(catalog: Catalog, code: string | null, stage: LifeStageCode): Temperament {
  const find = (target: string | null | undefined) => catalog.temperaments.find((t) => t.code === target)
  return find(code) ?? find(catalog.stageDefaults[stage]) ?? catalog.temperaments[0]
}
