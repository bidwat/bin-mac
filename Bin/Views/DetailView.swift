import SwiftUI
import EventKit

struct DetailView: View {
    let item: BinItem
    let onBack: () -> Void

    @Environment(AppState.self) private var appState
    @State private var showRaw: Bool = false
    @State private var lightboxIndex: Int? = nil

    var body: some View {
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
                    TypeLabel(type: item.type)
                    Spacer()
                    Text("\(item.ageText) ago")
                        .font(DS.mono(8))
                        .foregroundStyle(Color(hex: "B8B5AE"))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(DS.rule).frame(height: 1)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // Image gallery
                        if item.hasImages {
                            imageGallery
                                .padding(.bottom, 24)
                        }

                        // Main text
                        Text(showRaw ? rawText : item.displayText)
                            .font(DS.serif(21))
                            .foregroundStyle(DS.ink)
                            .lineSpacing(6)
                            .padding(.bottom, 28)
                            .animation(.easeInOut(duration: 0.2), value: showRaw)

                        // Entities
                        if !item.entities.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("ENTITIES")
                                    .font(DS.mono(8))
                                    .foregroundStyle(DS.muted)
                                    .tracking(1.0)
                                HStack(spacing: 6) {
                                    ForEach(item.entities, id: \.self) { entity in
                                        Text(entity)
                                            .font(DS.mono(8.5))
                                            .foregroundStyle(DS.muted)
                                            .tracking(0.4)
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 4)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 3)
                                                    .stroke(DS.rule, lineWidth: 1)
                                            )
                                    }
                                }
                            }
                            .padding(.bottom, 28)
                        }

                        // Raw toggle
                        Rectangle()
                            .fill(DS.rule)
                            .frame(height: 1)
                            .padding(.bottom, 18)

                        Button {
                            withAnimation { showRaw.toggle() }
                        } label: {
                            Text(showRaw ? "SHOW CLEAN" : "SHOW RAW INPUT")
                                .font(DS.mono(8.5))
                                .foregroundStyle(DS.muted)
                                .tracking(0.6)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 3)
                                        .stroke(DS.rule, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .padding(.bottom, 28)

                        // Resurfacing
                        Rectangle()
                            .fill(DS.rule)
                            .frame(height: 1)
                            .padding(.bottom, 18)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("RESURFACING")
                                .font(DS.mono(8))
                                .foregroundStyle(DS.muted)
                                .tracking(1.0)
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 1)
                                        .fill(DS.rule)
                                        .frame(height: 2)
                                    RoundedRectangle(cornerRadius: 1)
                                        .fill(DS.accent)
                                        .frame(width: geo.size.width * item.resurfacingScore, height: 2)
                                }
                            }
                            .frame(height: 2)
                            Text("score \(String(format: "%.2f", item.resurfacingScore)) · \(resurfaceLabel(item.resurfacingScore))")
                                .font(DS.mono(8.5))
                                .foregroundStyle(DS.muted)
                        }
                        .padding(.bottom, 28)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                    .padding(.bottom, 8)
                }

                // Action bar
                HStack(spacing: 6) {
                    actionButton("DONE",         primary: true)  { Task { await markDone() } }
                    actionButton("REMIND LATER", primary: false) { Task { await remindLater() } }
                    actionButton("ARCHIVE",      primary: false) { Task { await archive() } }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(DS.bg)
                .overlay(alignment: .top) {
                    Rectangle().fill(DS.rule).frame(height: 1)
                }
            }

            // Lightbox
            if let idx = lightboxIndex {
                LightboxView(images: item.images, startIndex: idx) {
                    lightboxIndex = nil
                }
                .zIndex(10)
            }
        }
    }

    // MARK: - Actions

    private func markDone() async {
        try? await APIService.shared.updateItem(id: item.id, patch: ["actionability": "never"])
        appState.items.removeAll { $0.id == item.id }
        onBack()
    }

    private func archive() async {
        try? await APIService.shared.deleteItem(id: item.id)
        appState.items.removeAll { $0.id == item.id }
        onBack()
    }

    private func remindLater() async {
        let store = EKEventStore()
        let status = EKEventStore.authorizationStatus(for: .reminder)
        let granted: Bool
        if status == .notDetermined {
            granted = (try? await store.requestFullAccessToReminders()) ?? false
        } else {
            granted = status == .fullAccess
        }
        guard granted else { onBack(); return }

        let reminder = EKReminder(eventStore: store)
        reminder.title = item.displayText
        reminder.calendar = store.defaultCalendarForNewReminders()
        let due = item.reminderDate ?? Calendar.current.date(byAdding: .day, value: 1,
                                                             to: Calendar.current.startOfDay(for: Date()))
                                         .flatMap { Calendar.current.date(byAdding: .hour, value: 9, to: $0) }
                                         ?? Date().addingTimeInterval(86400)
        reminder.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: due)
        reminder.addAlarm(EKAlarm(absoluteDate: due))
        try? store.save(reminder, commit: true)
        onBack()
    }

    private func resurfaceLabel(_ score: Double) -> String {
        switch score {
        case 0.9...: return "resurfaces tomorrow"
        case 0.75...: return "resurfaces in 2-3 days"
        case 0.6...:  return "resurfaces in ~1 week"
        case 0.45...: return "resurfaces in ~2 weeks"
        case 0.3...:  return "resurfaces in ~1 month"
        default:      return "resurfaces in ~2 months"
        }
    }

    private var rawText: String {
        let words = item.displayText.lowercased().replacingOccurrences(of: ".", with: "").split(separator: " ").prefix(12).joined(separator: " ")
        return "\u{201C}\(words)\u{2026}\u{201D} \u{2014} original input"
    }

    @ViewBuilder
    private func actionButton(_ label: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(DS.mono(8))
                .foregroundStyle(primary ? Color(hex: "F6F4EF") : DS.muted)
                .tracking(0.5)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(primary ? DS.ink : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(primary ? DS.ink : DS.rule, lineWidth: 1)
                )
                .cornerRadius(3)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Image gallery

    private var imageGallery: some View {
        let imgs = item.images
        return VStack(alignment: .leading, spacing: 4) {
            if imgs.count == 1 {
                ItemImage(attachment: imgs[0], cornerRadius: 4)
                    .frame(maxWidth: .infinity)
                    .frame(height: 160)
                    .onTapGesture { lightboxIndex = 0 }
                Text(imgs[0].label)
                    .font(DS.mono(8))
                    .foregroundStyle(DS.muted)
                    .tracking(0.4)
                    .padding(.top, 6)
            } else {
                ItemImage(attachment: imgs[0], cornerRadius: 4)
                    .frame(maxWidth: .infinity)
                    .frame(height: 140)
                    .onTapGesture { lightboxIndex = 0 }

                HStack(spacing: 4) {
                    ForEach(Array(imgs.dropFirst().prefix(2).enumerated()), id: \.offset) { i, img in
                        let isLast = i == 1 && imgs.count > 3
                        ZStack {
                            ItemImage(attachment: img, cornerRadius: 4)
                                .frame(maxWidth: .infinity)
                                .frame(height: 72)
                            if isLast {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color(hex: "0C0B09").opacity(0.5))
                                Text("+\(imgs.count - 3)")
                                    .font(DS.mono(13))
                                    .fontWeight(.medium)
                                    .foregroundStyle(Color(hex: "F6F4EF"))
                            }
                        }
                        .onTapGesture { lightboxIndex = i + 1 }
                    }
                }

                Text("\(imgs.count) attachments · tap to view")
                    .font(DS.mono(8))
                    .foregroundStyle(DS.muted)
                    .tracking(0.4)
                    .padding(.top, 6)
            }
        }
    }
}

// MARK: - Lightbox

struct LightboxView: View {
    let images: [ImageAttachment]
    let startIndex: Int
    let onClose: () -> Void

    @State private var currentIndex: Int

    init(images: [ImageAttachment], startIndex: Int, onClose: @escaping () -> Void) {
        self.images = images
        self.startIndex = startIndex
        self.onClose = onClose
        self._currentIndex = State(initialValue: startIndex)
    }

    var body: some View {
        ZStack {
            Color(hex: "0C0B09").opacity(0.96).ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                HStack {
                    Button {
                        onClose()
                    } label: {
                        Text("CLOSE")
                            .font(DS.mono(9))
                            .foregroundStyle(Color.white.opacity(0.4))
                            .tracking(0.6)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Text("\(currentIndex + 1) / \(images.count)")
                        .font(DS.mono(9))
                        .foregroundStyle(Color.white.opacity(0.3))
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 16)

                // Main image
                Spacer()
                let img = images[currentIndex]
                let aspect: CGFloat = img.aspect == "portrait" ? 3/4 : img.aspect == "landscape" ? 4/3 : 1
                ItemImage(attachment: img, cornerRadius: 4)
                    .aspectRatio(aspect, contentMode: .fit)
                    .padding(.horizontal, 24)
                    .overlay(alignment: .bottom) {
                        Text(img.label)
                            .font(DS.mono(9))
                            .foregroundStyle(Color.white.opacity(0.5))
                            .tracking(0.4)
                            .padding(.bottom, 8)
                    }

                Spacer()

                // Navigation
                HStack(spacing: 20) {
                    Button {
                        if currentIndex > 0 { currentIndex -= 1 }
                    } label: {
                        Text("← PREV")
                            .font(DS.mono(9))
                            .foregroundStyle(Color(hex: "F6F4EF"))
                            .tracking(0.6)
                            .opacity(currentIndex == 0 ? 0.25 : 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(currentIndex == 0)

                    Button {
                        if currentIndex < images.count - 1 { currentIndex += 1 }
                    } label: {
                        Text("NEXT →")
                            .font(DS.mono(9))
                            .foregroundStyle(Color(hex: "F6F4EF"))
                            .tracking(0.6)
                            .opacity(currentIndex == images.count - 1 ? 0.25 : 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(currentIndex == images.count - 1)
                }
                .padding(.vertical, 20)

                // Filmstrip
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(images.enumerated()), id: \.offset) { i, img in
                            ItemImage(attachment: img, cornerRadius: 3)
                                .frame(width: 48, height: 48)
                                .opacity(i == currentIndex ? 1 : 0.45)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 3)
                                        .stroke(Color.white.opacity(i == currentIndex ? 0.7 : 0), lineWidth: 1.5)
                                )
                                .onTapGesture { currentIndex = i }
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 30)
            }
        }
    }
}
