import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import { UpstreamError } from "../_shared/claude.ts"
import { summarizePending } from "../_shared/memory.ts"
import { validTimeZone } from "../_shared/prompts.ts"

declare const EdgeRuntime: { waitUntil(promise: Promise<unknown>): void }

export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    if (req.method !== "POST") {
      return Response.json({ error: "method_not_allowed" }, { status: 405 })
    }

    let body: Record<string, unknown> = {}
    try {
      body = await req.json()
    } catch { /* 본문이 없으면 기본 시간대 */ }

    // 앱이 기다리다 먼저 끊어도 요약은 끝까지 진행
    const work = summarizePending(ctx.supabaseAdmin, ctx.userClaims!.id, validTimeZone(body.timeZone))
    EdgeRuntime.waitUntil(work.catch(() => {}))

    try {
      return Response.json({ summarized: await work })
    } catch (error) {
      if (error instanceof UpstreamError) {
        console.error("anthropic", error.status, error.body)
        return Response.json({ error: "upstream", status: error.status }, { status: 502 })
      }
      console.error(error)
      return Response.json({ error: "internal" }, { status: 500 })
    }
  }),
}
