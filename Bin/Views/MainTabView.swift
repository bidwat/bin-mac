import SwiftUI

#Preview {
    let state = AppState()
    state.onboardingComplete = true
    return MainTabView()
        .environment(state)
        .environment(AuthService())
}

enum NavScreen: Hashable {
    case detail(BinItem)
    case memory
}

struct MainTabView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedTab: BinTab = .feed
    @State private var navStack: [NavScreen] = []

    private var tabBg: Color {
        selectedTab == .digest ? DS.digestBg : DS.bg
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Main content area
            VStack(spacing: 0) {
                ZStack {
                    switch selectedTab {
                    case .feed:
                        FeedView(
                            onDetail: { item in navStack.append(.detail(item)) },
                            onMemory: { navStack.append(.memory) }
                        )
                        .transition(.opacity)
                    case .collections:
                        CollectionsView(
                            onDetail: { item in navStack.append(.detail(item)) },
                            onViewAll: { collection in
                                appState.collectionFilter = collection.type
                                withAnimation(.easeInOut(duration: 0.15)) { selectedTab = .feed }
                            }
                        )
                        .transition(.opacity)
                    case .digest:
                        DigestView()
                            .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.15), value: selectedTab)

                // Custom tab bar
                CustomTabBar(selected: $selectedTab, bg: tabBg)
            }
            .ignoresSafeArea(edges: .bottom)

            // Pushed screens (detail / memory) as full-screen overlays
            ForEach(Array(navStack.enumerated()), id: \.offset) { _, screen in
                Group {
                    switch screen {
                    case .detail(let item):
                        DetailView(item: item, onBack: { navStack.removeLast() })
                    case .memory:
                        MemoryView(onBack: { navStack.removeLast() })
                    }
                }
                .background(DS.bg)
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing),
                    removal: .move(edge: .trailing)
                ))
                .zIndex(Double(navStack.count))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: navStack.count)
    }
}
