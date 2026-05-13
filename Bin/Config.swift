import Foundation

enum Config {
    // Set BIN_API_BASE_URL in your .xcconfig or scheme environment variables.
    // Local dev: http://localhost:3000  Production: https://your-app.vercel.app
    nonisolated(unsafe) static var apiBaseURL: URL {
        if let s = Bundle.main.infoDictionary?["BIN_API_BASE_URL"] as? String,
           let url = URL(string: s) { return url }
        return URL(string: "http://localhost:3000")!
    }

    // Set BIN_SUPABASE_URL in Xcode Build Settings (or your .xcconfig).
    // Example: https://abcdefghijkl.supabase.co
    nonisolated(unsafe) static var supabaseURL: URL {
        if let s = Bundle.main.infoDictionary?["BIN_SUPABASE_URL"] as? String,
           !s.hasPrefix("YOUR-"), let url = URL(string: s) { return url }
        return URL(string: "https://placeholder.supabase.co")!  // auth calls will fail with clear error
    }

    // Set BIN_SUPABASE_ANON_KEY in Xcode Build Settings (or your .xcconfig).
    nonisolated(unsafe) static var supabaseAnonKey: String {
        if let s = Bundle.main.infoDictionary?["BIN_SUPABASE_ANON_KEY"] as? String,
           !s.hasPrefix("YOUR-"), !s.isEmpty { return s }
        return ""
    }
}
