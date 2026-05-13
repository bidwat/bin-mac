import SwiftUI

#Preview {
    ContentView()
        .environment(AppState())
        .environment(AuthService())
}

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(AuthService.self) private var auth

    var body: some View {
        Group {
            if !auth.isAuthenticated {
                AuthView()
            } else if !appState.onboardingComplete {
                OnboardingView()
            } else {
                MainTabView()
            }
        }
        .task(id: auth.isAuthenticated) {
            guard auth.isAuthenticated else { return }
            await appState.loadAll()
        }
        .animation(.easeInOut(duration: 0.3), value: auth.isAuthenticated)
        .animation(.easeInOut(duration: 0.3), value: appState.onboardingComplete)
    }
}
