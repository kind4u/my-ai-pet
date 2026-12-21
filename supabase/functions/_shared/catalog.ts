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
  size: "small" | "medium" | "large"
  isSpecial: boolean
}

export interface AdoptionSource {
  code: string
  label: string
  description: string
  candidateCount: number
  minAgeMonths: number
  maxAgeMonths: number
  rehomable: boolean
  /** 정확한 확률 대신 내려 주는 등급 */
  specialChance: SpecialChance
}

export type SpecialChance = "high" | "slightlyHigh" | "normal" | "low"

/** 후보 세트에 특별 견종이 한 마리라도 나올 확률로 등급을 정함 */
export function specialChance(rate: number, candidateCount: number): SpecialChance {
  const chance = 1 - Math.pow(1 - rate, candidateCount)
  if (chance >= 0.35) return "high"
  if (chance >= 0.2) return "slightlyHigh"
  if (chance >= 0.1) return "normal"
  return "low"
}

export interface Catalog {
  temperaments: Temperament[]
  breeds: Breed[]
  adoptionSources: AdoptionSource[]
}

export async function loadCatalog(db: Db): Promise<Catalog> {
  const [temperaments, breeds, sources] = await Promise.all([
    db.from("temperaments")
      .select("code, label, energy, affection, courage, attitude, speech, off_topic_reply, cooldown_reply")
      .order("sort_order"),
    db.from("breeds").select("code, label, size, is_special").order("label"),
    db.from("adoption_sources")
      .select("code, label, description, candidate_count, min_age_months, max_age_months, rehomable, special_rate")
      .order("sort_order"),
  ])
  for (const { error } of [temperaments, breeds, sources]) {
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
      isSpecial: row.is_special,
    })),
    // deno-lint-ignore no-explicit-any
    adoptionSources: sources.data.map((row: any) => ({
      code: row.code,
      label: row.label,
      description: row.description,
      candidateCount: row.candidate_count,
      minAgeMonths: row.min_age_months,
      maxAgeMonths: row.max_age_months,
      rehomable: row.rehomable,
      specialChance: specialChance(Number(row.special_rate), row.candidate_count),
    })),
  }
}

/** 성격이 목록에 없으면 첫 번째 성격 */
export function resolveTemperament(catalog: Catalog, code: string | null): Temperament {
  return catalog.temperaments.find((t) => t.code === code) ?? catalog.temperaments[0]
}
