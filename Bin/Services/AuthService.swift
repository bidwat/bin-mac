import Foundation

@Observable
@MainActor
final class AuthService {
    static let shared = AuthService()

    private(set) var accessToken: String?
    private(set) var isAuthenticated: Bool = false

    private let supabaseURL: URL
    private let anonKey: String

    private enum KC {
        static let accessToken  = "bin.auth.access_token"
        static let refreshToken = "bin.auth.refresh_token"
        static let expiresAt    = "bin.auth.expires_at"
    }

    init() {
        self.supabaseURL = Config.supabaseURL
        self.anonKey = Config.supabaseAnonKey
        restoreSession()
    }

    // MARK: - Email auth

    func signIn(email: String, password: String) async throws {
        let session = try await post("/auth/v1/token?grant_type=password",
                                     body: ["email": email, "password": password, "grant_type": "password"])
        store(session)
    }

    func signUp(email: String, password: String) async throws {
        let session = try await post("/auth/v1/signup",
                                     body: ["email": email, "password": password])
        store(session)
    }

    // MARK: - Apple Sign-In

    func signInWithApple(identityToken: String) async throws {
        let session = try await post("/auth/v1/token?grant_type=id_token",
                                     body: ["provider": "apple", "id_token": identityToken, "grant_type": "id_token"])
        store(session)
    }

    // MARK: - Refresh + sign out

    func refreshIfNeeded() async throws {
        guard let expiresAtStr = keychainRead(KC.expiresAt),
              let expiresAt = Double(expiresAtStr) else { return }
        guard Date().timeIntervalSince1970 > expiresAt - 300 else { return }
        try await refresh()
    }

    func signOut() {
        keychainDelete(KC.accessToken); keychainDelete(KC.refreshToken); keychainDelete(KC.expiresAt)
        accessToken = nil
        isAuthenticated = false
    }

    // MARK: - Internal

    private func refresh() async throws {
        guard let rt = keychainRead(KC.refreshToken) else { throw AuthError.noSession }
        let session = try await post("/auth/v1/token?grant_type=refresh_token",
                                     body: ["refresh_token": rt, "grant_type": "refresh_token"])
        store(session)
    }

    private func restoreSession() {
        guard let token = keychainRead(KC.accessToken),
              let expiresAtStr = keychainRead(KC.expiresAt),
              let expiresAt = Double(expiresAtStr) else { return }
        accessToken = token
        isAuthenticated = true
        if Date().timeIntervalSince1970 > expiresAt - 300 {
            Task { try? await refresh() }
        }
    }

    private struct AuthSession: Decodable {
        let accessToken: String?
        let refreshToken: String?
        let expiresIn: Int?
    }

    private struct SupabaseError: Decodable {
        let msg: String?
        let message: String?
        let errorDescription: String?
        var bestMessage: String { msg ?? message ?? errorDescription ?? "" }
    }

    private func post(_ path: String, body: [String: String]) async throws -> AuthSession {
        guard let url = URL(string: supabaseURL.absoluteString + path) else { throw AuthError.serverError("Invalid URL") }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(anonKey, forHTTPHeaderField: "apikey")
        req.httpBody = try? JSONEncoder().encode(body)
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let decoder = JSONDecoder(); decoder.keyDecodingStrategy = .convertFromSnakeCase
            let errMsg = (try? decoder.decode(SupabaseError.self, from: data))?.bestMessage
                ?? "Authentication failed (\(http.statusCode))"
            throw AuthError.serverError(errMsg)
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let session = try decoder.decode(AuthSession.self, from: data)
        guard session.accessToken != nil else {
            throw AuthError.serverError("Check your email to confirm your account.")
        }
        return session
    }

    private func store(_ session: AuthSession) {
        guard let token = session.accessToken else { return }
        let expiresAt = Date().timeIntervalSince1970 + Double(session.expiresIn ?? 3600)
        keychainWrite(KC.accessToken, value: token)
        if let rt = session.refreshToken { keychainWrite(KC.refreshToken, value: rt) }
        keychainWrite(KC.expiresAt, value: String(expiresAt))
        accessToken = token
        isAuthenticated = true
    }

    // MARK: - Keychain helpers

    private func keychainWrite(_ key: String, value: String) {
        let data = Data(value.utf8)
        let q: [CFString: Any] = [kSecClass: kSecClassGenericPassword,
                                   kSecAttrAccount: key, kSecValueData: data,
                                   kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock]
        SecItemDelete(q as CFDictionary)
        SecItemAdd(q as CFDictionary, nil)
    }

    private func keychainRead(_ key: String) -> String? {
        let q: [CFString: Any] = [kSecClass: kSecClassGenericPassword,
                                   kSecAttrAccount: key, kSecReturnData: true,
                                   kSecMatchLimit: kSecMatchLimitOne]
        var result: AnyObject?
        SecItemCopyMatching(q as CFDictionary, &result)
        guard let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func keychainDelete(_ key: String) {
        let q: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrAccount: key]
        SecItemDelete(q as CFDictionary)
    }
}

enum AuthError: LocalizedError {
    case noSession
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .noSession: return "No active session — please sign in."
        case .serverError(let msg): return msg
        }
    }
}
