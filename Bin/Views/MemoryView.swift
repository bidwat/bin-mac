import SwiftUI

struct MemoryView: View {
    @Environment(AppState.self) private var appState
    let onBack: () -> Void

    @State private var showWidgetPreview: Bool = false
    @State private var confirmDeleteEntry: MemoryEntry? = nil

    var body: some View {
        if showWidgetPreview {
            WidgetPreviewView(onBack: { showWidgetPreview = false })
        } else {
            memoryContent
        }
    }

    private var memoryContent: some View {
        ZStack {
            DS.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                // Nav bar
                HStack(spacing: 12) {
                    Button(action: onBack) {
                        Text("← BACK")
                            .font(DS.mono(9))
                            .foregroundStyle(DS.muted)
                            .tracking(0.6)
                    }
                    .buttonStyle(.plain)
                    Text("WHAT BIN KNOWS ABOUT YOU")
                        .font(DS.mono(9))
                        .foregroundStyle(DS.ink)
                        .tracking(0.6)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(DS.rule).frame(height: 1)
                }

                ScrollView {
                    VStack(spacing: 0) {
                        // Section header
                        VStack(alignment: .leading, spacing: 4) {
                            Text("MEMORY PROFILE · \(appState.memoryEntries.count) \(appState.memoryEntries.count == 1 ? "entry" : "entries")")
                                .font(DS.mono(8))
                                .foregroundStyle(DS.muted)
                                .tracking(1.0)
                            Text("Built from your onboarding answers and inferred from what you add. Tap × to delete.")
                                .font(DS.sans(12))
                                .foregroundStyle(DS.muted)
                                .lineSpacing(3)
                        }
                        .padding(.vertical, 18)
                        .frame(maxWidth: .infinity, alignment: .leading)

                        // Memory entries
                        ForEach(appState.memoryEntries) { entry in
                            memoryEntryRow(entry)
                        }

                        if appState.memoryEntries.isEmpty {
                            Text("Memory profile cleared.")
                                .font(DS.serif(15, italic: true))
                                .foregroundStyle(DS.muted)
                                .padding(.vertical, 20)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        // Settings section
                        Text("SETTINGS")
                            .font(DS.mono(8))
                            .foregroundStyle(DS.muted)
                            .tracking(1.0)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 20)
                            .padding(.bottom, 14)

                        @Bindable var state = appState
                        toggleRow("Auto-create Reminders", value: $state.autoReminders)
                        toggleRow("Auto-create Calendar events", value: $state.autoEvents)

                        // Widget row
                        Button { showWidgetPreview = true } label: {
                            HStack {
                                Text("Widget & Action Button")
                                    .font(DS.sans(13))
                                    .foregroundStyle(DS.ink)
                                Spacer()
                                Text("PREVIEW →")
                                    .font(DS.mono(9))
                                    .foregroundStyle(DS.muted)
                            }
                            .padding(.vertical, 14)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(DS.rule).frame(height: 1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
            }
        }
        .onAppear { Task { await appState.loadMemory() } }
        .confirmationDialog("Delete this memory?", isPresented: Binding(
            get: { confirmDeleteEntry != nil },
            set: { if !$0 { confirmDeleteEntry = nil } }
        ), titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let entry = confirmDeleteEntry {
                    withAnimation { appState.removeMemoryEntry(entry) }
                    confirmDeleteEntry = nil
                }
            }
        }
    }

    private func memoryEntryRow(_ entry: MemoryEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(entry.source.uppercased())
                        .font(DS.mono(7.5))
                        .foregroundStyle(entry.source == "onboarding" ? DS.accent : DS.muted)
                        .tracking(0.8)
                    Text(entry.age)
                        .font(DS.mono(7.5))
                        .foregroundStyle(Color(hex: "B8B5AE"))
                }
                Text(entry.statement)
                    .font(DS.sans(13))
                    .foregroundStyle(DS.ink)
                    .lineSpacing(3)
                    .padding(.bottom, 8)

                // Confidence bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(DS.rule)
                            .frame(height: 2)
                        RoundedRectangle(cornerRadius: 1)
                            .fill(entry.confidence > 0.8 ? DS.ink : entry.confidence > 0.6 ? DS.accent : Color(hex: "B8B5AE"))
                            .frame(width: geo.size.width * entry.confidence, height: 2)
                            .animation(.easeOut(duration: 0.6), value: entry.confidence)
                    }
                }
                .frame(height: 2)

                Text("\(Int(entry.confidence * 100))% confidence")
                    .font(DS.mono(7.5))
                    .foregroundStyle(DS.muted)
                    .padding(.top, 4)
            }

            Button {
                confirmDeleteEntry = entry
            } label: {
                Text("×")
                    .font(.system(size: 16))
                    .foregroundStyle(Color(hex: "C8C5BD"))
                    .padding(4)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.rule).frame(height: 1)
        }
    }

    @ViewBuilder
    private func toggleRow(_ label: String, value: Binding<Bool>) -> some View {
        HStack {
            Text(label)
                .font(DS.sans(13))
                .foregroundStyle(DS.ink)
            Spacer()
            ToggleSwitch(isOn: value)
        }
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.rule).frame(height: 1)
        }
    }
}

// MARK: - Custom toggle matching design

struct ToggleSwitch: View {
    @Binding var isOn: Bool

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(isOn ? DS.ink : DS.rule)
                .frame(width: 38, height: 22)
            Circle()
                .fill(isOn ? Color(hex: "F6F4EF") : DS.muted)
                .frame(width: 16, height: 16)
                .padding(3)
        }
        .animation(.easeInOut(duration: 0.2), value: isOn)
        .onTapGesture { isOn.toggle() }
    }
}

// MARK: - Widget preview

struct WidgetPreviewView: View {
    let onBack: () -> Void

    var body: some View {
        ZStack {
            DS.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Button(action: onBack) {
                        Text("← BACK")
                            .font(DS.mono(9))
                            .foregroundStyle(DS.muted)
                            .tracking(0.6)
                    }
                    .buttonStyle(.plain)
                    Text("WIDGET PREVIEW")
                        .font(DS.mono(9))
                        .foregroundStyle(DS.ink)
                        .tracking(0.6)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(DS.rule).frame(height: 1)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // Home screen widget
                        sectionLabel("HOME SCREEN WIDGET")
                        homeWidget
                            .padding(.bottom, 24)

                        // Lock screen widget
                        sectionLabel("LOCK SCREEN WIDGET")
                        lockWidget
                            .padding(.bottom, 24)

                        // Action button
                        sectionLabel("ACTION BUTTON (iPhone)")
                        actionButton
                            .padding(.bottom, 24)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 20)
                }
            }
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(DS.mono(8))
            .foregroundStyle(DS.muted)
            .tracking(1.0)
            .padding(.bottom, 20)
    }

    private var homeWidget: some View {
        ZStack(alignment: .topLeading) {
            // Background texture
            Color(hex: "0C0B09")
            Canvas { ctx, size in
                var path = Path()
                var x: CGFloat = -size.height
                while x < size.width + size.height {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                    x += 6
                }
                ctx.stroke(path, with: .color(.white.opacity(0.04)), lineWidth: 0.5)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Bin")
                    .font(DS.serif(16, italic: true))
                    .fontWeight(.bold)
                    .foregroundStyle(Color(hex: "F6F4EF"))

                HStack(spacing: 8) {
                    Text("throw something in…")
                        .font(DS.sans(11))
                        .foregroundStyle(Color.white.opacity(0.4))
                    Spacer()
                    ZStack {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(DS.accent)
                            .frame(width: 24, height: 24)
                        Image(systemName: "mic.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.08))
                .cornerRadius(6)

                Text("9 items this week")
                    .font(DS.mono(7))
                    .foregroundStyle(Color.white.opacity(0.25))
                    .tracking(0.6)
            }
            .padding(16)
        }
        .cornerRadius(14)
        .frame(height: 110)
    }

    private var lockWidget: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Bin")
                    .font(DS.serif(12, italic: true))
                    .fontWeight(.bold)
                    .foregroundStyle(Color(hex: "F6F4EF"))
                Spacer()
                Text("TODAY'S THOUGHT")
                    .font(DS.mono(7))
                    .foregroundStyle(Color(hex: "4A4845"))
                    .tracking(0.6)
            }
            Text("Lock screen widget: one resurfaced item per day — your thought of the day.")
                .font(DS.sans(11))
                .foregroundStyle(Color(hex: "C8C5BD"))
                .lineSpacing(3)
                .italic()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color(hex: "1A1714"))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color(hex: "2A2520"), lineWidth: 1)
        )
        .cornerRadius(10)
    }

    private var actionButton: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(DS.ink)
                    .frame(width: 36, height: 36)
                Image(systemName: "mic.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Color(hex: "F6F4EF"))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Action Button → Bin capture")
                    .font(DS.sans(12))
                    .fontWeight(.medium)
                    .foregroundStyle(DS.ink)
                Text("Opens full-screen voice mode instantly")
                    .font(DS.mono(8))
                    .foregroundStyle(DS.muted)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.cream)
        .cornerRadius(10)
    }
}
