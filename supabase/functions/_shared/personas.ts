import { type Persona, parsePersona } from "./prompts.ts"

// deno-lint-ignore no-explicit-any
type Db = any

const COLUMNS = "name, age_months, birthday, temperament, address, favorites, fears"

export async function loadPersona(db: Db, userId: string): Promise<Persona | null> {
  const { data, error } = await db.from("pet_personas").select(COLUMNS).eq("user_id", userId).maybeSingle()
  if (error) throw error
  if (!data) return null
  return parsePersona({
    name: data.name,
    ageMonths: data.age_months,
    birthday: data.birthday,
    temperament: data.temperament,
    address: data.address,
    favorites: data.favorites,
    fears: data.fears,
  })
}

export async function savePersona(db: Db, userId: string, persona: Persona): Promise<void> {
  const { error } = await db.from("pet_personas").upsert({
    user_id: userId,
    name: persona.name,
    age_months: persona.ageMonths,
    birthday: persona.birthday,
    temperament: persona.temperament,
    address: persona.address,
    favorites: persona.favorites,
    fears: persona.fears,
    updated_at: new Date().toISOString(),
  })
  if (error) throw error
}
