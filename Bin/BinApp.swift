import SwiftUI

@main
struct BinApp: App {
    @State private var appState = AppState()
    @State private var auth = AuthService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
                .environment(auth)
        }
    }
}
