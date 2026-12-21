// public.pet_age_months와 같은 규칙. 바꾸면 둘 다 바꿔야 함
export const MAX_AGE_MONTHS = 144
const STEP_MONTHS = 3
const STEP_MS = 48 * 60 * 60 * 1000

export function petAge(adoptionAgeMonths: number, adoptedAt: Date, now = new Date()): {
  ageMonths: number
  nextGrowthAt: Date | null
} {
  const steps = Math.floor(Math.max(0, now.getTime() - adoptedAt.getTime()) / STEP_MS)
  const ageMonths = Math.min(MAX_AGE_MONTHS, adoptionAgeMonths + steps * STEP_MONTHS)
  if (ageMonths >= MAX_AGE_MONTHS) return { ageMonths, nextGrowthAt: null }
  return { ageMonths, nextGrowthAt: new Date(adoptedAt.getTime() + (steps + 1) * STEP_MS) }
}
