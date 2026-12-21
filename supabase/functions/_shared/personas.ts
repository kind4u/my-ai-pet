import { petAge } from "./age.ts"
import type { Persona, Profile } from "./prompts.ts"

// deno-lint-ignore no-explicit-any
type Db = any

const COLUMNS = "name, temperament, breed, address, favorites, fears, adoption_source, adopted_at, adoption_age_months"

export interface Candidate {
  slot: number
  source: string
  breed: string
  temperament: string | null
  ageMonths: number
}

/** 고른 자리에 후보가 없음 */
export class NoCandidateError extends Error {}
/** 이미 펫이 있어서 입양할 수 없음 */
export class AlreadyAdoptedError extends Error {}
/** 목록에 없는 입양 장소 */
export class UnknownSourceError extends Error {}

export async function loadPersona(db: Db, userId: string, now = new Date()): Promise<Persona | null> {
  const { data, error } = await db.from("pet_personas").select(COLUMNS).eq("user_id", userId).maybeSingle()
  if (error) throw error
  if (!data) return null
  const age = petAge(data.adoption_age_months, new Date(data.adopted_at), now)
  return {
    name: data.name,
    address: data.address,
    favorites: data.favorites,
    fears: data.fears,
    ageMonths: age.ageMonths,
    nextGrowthAt: age.nextGrowthAt?.toISOString() ?? null,
    temperament: data.temperament,
    breed: data.breed,
    adoptionSource: data.adoption_source,
  }
}

/** 이름·호칭·좋아하는 것·무서워하는 것만 바꿈. 펫이 없으면 false */
export async function updateProfile(db: Db, userId: string, profile: Profile): Promise<boolean> {
  const { data, error } = await db.from("pet_personas")
    .update({ ...profile, updated_at: new Date().toISOString() })
    .eq("user_id", userId)
    .select("user_id")
  if (error) throw error
  return data.length > 0
}

function toCandidate(row: Record<string, unknown>): Candidate {
  return {
    slot: row.slot as number,
    source: row.source as string,
    breed: row.breed as string,
    temperament: row.temperament as string | null,
    ageMonths: row.age_months as number,
  }
}

export async function loadCandidates(db: Db, userId: string): Promise<Candidate[]> {
  const { data, error } = await db.from("adoption_candidates")
    .select("slot, source, breed, temperament, age_months")
    .eq("user_id", userId)
    .order("slot")
  if (error) throw error
  return data.map(toCandidate)
}

/** 이미 뽑아 둔 세트가 있으면 장소와 상관없이 그 세트를 돌려줌 */
export async function drawCandidates(db: Db, userId: string, source: string): Promise<Candidate[]> {
  const { data, error } = await db.rpc("generate_adoption_candidates", { p_user_id: userId, p_source: source })
  if (error?.message?.includes("unknown adoption source")) throw new UnknownSourceError(error.message)
  if (error) throw error
  return data.map(toCandidate)
}

export async function adopt(db: Db, userId: string, slot: number, profile: Profile): Promise<void> {
  const { error } = await db.rpc("adopt_candidate", {
    p_user_id: userId,
    p_slot: slot,
    p_name: profile.name,
    p_address: profile.address,
    p_favorites: profile.favorites,
    p_fears: profile.fears,
  })
  if (error?.code === "P0002") throw new NoCandidateError(error.message)
  if (error?.code === "23505") throw new AlreadyAdoptedError(error.message)
  if (error) throw error
}
