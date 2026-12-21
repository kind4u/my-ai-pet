import "@supabase/functions-js/edge-runtime.d.ts"
import { withSupabase } from "@supabase/server"
import {
  AlreadyAdoptedError,
  NoCandidateError,
  UnknownSourceError,
  adopt,
  drawCandidates,
  loadPersona,
} from "../_shared/personas.ts"
import { parseProfile } from "../_shared/prompts.ts"

export default {
  fetch: withSupabase({ auth: "user" }, async (req, ctx) => {
    const userId = ctx.userClaims!.id
    const db = ctx.supabaseAdmin
    const action = new URL(req.url).pathname.split("/").pop()

    if (req.method !== "POST") {
      return Response.json({ error: "method_not_allowed" }, { status: 405 })
    }
    let body: Record<string, unknown>
    try {
      body = await req.json()
    } catch {
      return Response.json({ error: "invalid_json" }, { status: 400 })
    }

    try {
      if (action === "candidates") {
        if (typeof body?.source !== "string") {
          return Response.json({ error: "invalid_request" }, { status: 400 })
        }
        if (await loadPersona(db, userId)) {
          return Response.json({ error: "already_adopted" }, { status: 409 })
        }
        return Response.json({ candidates: await drawCandidates(db, userId, body.source) })
      }

      if (action === "adopt") {
        if (!Number.isInteger(body?.slot) || typeof body?.name !== "string" || !body.name.trim()) {
          return Response.json({ error: "invalid_request" }, { status: 400 })
        }
        await adopt(db, userId, body.slot as number, parseProfile(body))
        return Response.json({ persona: await loadPersona(db, userId) })
      }

      return Response.json({ error: "not_found" }, { status: 404 })
    } catch (error) {
      if (error instanceof UnknownSourceError) return Response.json({ error: "unknown_source" }, { status: 400 })
      if (error instanceof NoCandidateError) return Response.json({ error: "no_candidate" }, { status: 409 })
      if (error instanceof AlreadyAdoptedError) return Response.json({ error: "already_adopted" }, { status: 409 })
      console.error(error)
      return Response.json({ error: "internal" }, { status: 500 })
    }
  }),
}
