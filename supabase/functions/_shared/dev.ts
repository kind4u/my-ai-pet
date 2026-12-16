const developers = new Set(
  (Deno.env.get("GUARD_TEST_USER_IDS") ?? "").split(",").map((id) => id.trim()).filter(Boolean),
)

export function isDeveloper(userId: string): boolean {
  return developers.has(userId)
}
