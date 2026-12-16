import Foundation
import Supabase

enum Backend {
    static let url = URL(string: "https://vsxrqjbbbbbxqicatmmj.supabase.co")!
    static let publishableKey = "sb_publishable_AmorYLVQJiOZl0FaqXAzJA_ua3etOlt"
    static let client = SupabaseClient(
        supabaseURL: url,
        supabaseKey: publishableKey,
        options: SupabaseClientOptions(auth: .init(emitLocalSessionAsInitialSession: true))
    )

    private static var signInTask: Task<Session, Error>?

    static func session() async throws -> Session {
        if let session = try? await client.auth.session {
            return session
        }
        if let signInTask {
            return try await signInTask.value
        }
        let task = Task { try await client.auth.signInAnonymously() }
        signInTask = task
        defer { signInTask = nil }
        return try await task.value
    }

    static func accessToken() async throws -> String {
        try await session().accessToken
    }

    static func invoke(_ function: String, method: String = "POST", body: JSONValue? = nil) async throws -> JSONValue {
        let accessToken = try await accessToken()

        var request = URLRequest(url: url.appending(path: "functions/v1/\(function)"))
        request.httpMethod = method
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
        }

        #if DEBUG
        print("──── \(method) \(function) 요청 ────\n\(body?.prettyPrinted ?? "")")
        #endif
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            throw ClaudeError.http(status: status, body: String(decoding: data, as: UTF8.self))
        }

        let json = try JSONDecoder().decode(JSONValue.self, from: data)
        #if DEBUG
        print("──── \(function) 응답 ────\n\(json.prettyPrinted)")
        #endif
        return json
    }
}
