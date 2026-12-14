import Foundation
import Supabase

enum Backend {
    static let url = URL(string: "https://vsxrqjbbbbbxqicatmmj.supabase.co")!
    static let publishableKey = "sb_publishable_AmorYLVQJiOZl0FaqXAzJA_ua3etOlt"
    static let client = SupabaseClient(supabaseURL: url, supabaseKey: publishableKey)

    private static var signInTask: Task<Session, Error>?

    static func accessToken() async throws -> String {
        if let session = try? await client.auth.session {
            return session.accessToken
        }
        if let signInTask {
            return try await signInTask.value.accessToken
        }
        let task = Task { try await client.auth.signInAnonymously() }
        signInTask = task
        defer { signInTask = nil }
        return try await task.value.accessToken
    }
}
