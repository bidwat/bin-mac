import SwiftUI
import AVFoundation
import EventKit
import PhotosUI

struct FeedView: View {
    @Environment(AppState.self) private var appState
    var onDetail: (BinItem) -> Void
    var onMemory: () -> Void

    @State private var filter: ItemType? = nil
    @State private var inputText: String = ""
    @State private var isRecording: Bool = false
    @State private var recordingSeconds: Int = 0
    @State private var showSearch: Bool = false
    @State private var selectedPhoto: PhotosPickerItem? = nil
    @State private var feedError: String? = nil

    // Audio recording
    @State private var audioRecorder: AVAudioRecorder?
    @State private var audioFileURL: URL?

    init(onDetail: @escaping (BinItem) -> Void, onMemory: @escaping () -> Void) {
        self.onDetail = onDetail
        self.onMemory = onMemory
    }

    private var filters: [ItemType?] { [nil] + ItemType.allCases }
    private var filteredItems: [BinItem] {
        guard let f = filter else { return appState.items }
        return appState.items.filter { $0.type == f }
    }

    var body: some View {
        ZStack {
            DS.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                feedHeader
                filterStrip
                Divider().overlay(DS.rule)

                // Error banner
                if let err = feedError {
                    HStack(spacing: 8) {
                        Text(err)
                            .font(DS.sans(12))
                            .foregroundStyle(DS.ink)
                        Spacer()
                        Button { feedError = nil } label: {
                            Text("×").font(.system(size: 14)).foregroundStyle(DS.muted)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Color(hex: "F5E6D8"))
                    .overlay(alignment: .bottom) { Rectangle().fill(DS.rule).frame(height: 1) }
                }

                ScrollView {
                    LazyVStack(spacing: 0) {
                        if filteredItems.isEmpty && !appState.isLoadingFeed {
                            VStack(spacing: 8) {
                                Text(filter == nil ? "Nothing in Bin yet." : "No \(filter!.label.lowercased()) items.")
                                    .font(DS.serif(16, italic: true))
                                    .foregroundStyle(DS.muted)
                                    .padding(.top, 40)
                                Text(filter == nil ? "Throw something in below." : "")
                                    .font(DS.sans(12))
                                    .foregroundStyle(DS.muted)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        ForEach(filteredItems) { item in
                            Group {
                                if item.isProcessing {
                                    ProcessingCard()
                                } else {
                                    FeedCard(item: item)
                                        .contentShape(Rectangle())
                                        .onTapGesture { onDetail(item) }
                                }
                            }
                        }
                        // Load more trigger
                        if appState.feedCursor != nil {
                            Color.clear.frame(height: 1)
                                .onAppear { Task { await appState.loadMoreFeed() } }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                }
                .frame(maxHeight: .infinity)
                .refreshable {
                    do {
                        try await appState.loadFeedThrows(refresh: true)
                        feedError = nil
                    } catch {
                        feedError = "Couldn't refresh — check your connection."
                    }
                }

                captureBar
            }

            // Recording overlay
            if isRecording {
                RecordingOverlay(seconds: recordingSeconds) {
                    stopRecording()
                }
                .transition(.opacity)
                .zIndex(10)
            }

            // Reminder routing sheet (driven by appState.reminderItem after API classifies)
            if let item = appState.reminderItem {
                ReminderSheet(item: item) { action in
                    let capturedItem = item
                    appState.reminderItem = nil
                    if action == "always" {
                        appState.autoReminders = true
                        Task { try? await APIService.shared.updateProfile(autoReminders: true) }
                    }
                    if action == "once" || action == "always" {
                        Task { await createReminder(for: capturedItem) }
                    }
                }
                .transition(.move(edge: .bottom))
                .zIndex(20)
            }

            // Inline search sheet
            if showSearch {
                SearchSheet(onClose: { showSearch = false }, onDetail: onDetail)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .zIndex(30)
            }
        }
        .task {
            if appState.items.isEmpty {
                await appState.loadFeed(refresh: true)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isRecording)
        .animation(.easeInOut(duration: 0.2), value: appState.reminderItem == nil)
        .animation(.easeOut(duration: 0.15), value: showSearch)
        .onChange(of: selectedPhoto) { _, newItem in
            guard let item = newItem else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    let mimeType = determineMimeType(item: item)
                    appState.addImageItem(imageData: data, mimeType: mimeType)
                }
                selectedPhoto = nil
            }
        }
        .onChange(of: appState.collectionFilter) { _, newFilter in
            if let f = newFilter {
                withAnimation(.easeInOut(duration: 0.12)) { filter = f }
                appState.collectionFilter = nil
            }
        }
    }

    // MARK: - Header

    private var feedHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Bin")
                .font(DS.serif(30, italic: true))
                .fontWeight(.bold)
                .foregroundStyle(DS.ink)
                .tracking(-0.3)

            Spacer()

            Button { showSearch = true } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(DS.ink)
            }
            .buttonStyle(.plain)

            Button { onMemory() } label: {
                ZStack {
                    Circle()
                        .fill(DS.ink)
                        .frame(width: 24, height: 24)
                    Text("M")
                        .font(DS.mono(9))
                        .fontWeight(.medium)
                        .foregroundStyle(Color(hex: "F6F4EF"))
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 0)
    }

    // MARK: - Filter strip

    private var filterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(filters, id: \.self) { f in
                    let label = f?.label ?? "ALL"
                    let active = filter == f
                    Button {
                        withAnimation(.easeInOut(duration: 0.12)) { filter = f }
                    } label: {
                        VStack(spacing: 0) {
                            Text(label)
                                .font(DS.mono(8.5))
                                .foregroundStyle(active ? DS.ink : DS.muted)
                                .tracking(0.7)
                                .padding(.horizontal, 10)
                                .padding(.bottom, 8)
                                .padding(.top, 4)
                            Rectangle()
                                .fill(active ? DS.accent : Color.clear)
                                .frame(height: 1.5)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
        }
    }

    // MARK: - Capture bar

    private var captureBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            // Mic button
            Button { Task { await startRecording() } } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(DS.ink)
                        .frame(width: 38, height: 38)
                    Image(systemName: "mic.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(hex: "F6F4EF"))
                }
            }
            .buttonStyle(.plain)

            // Photo picker button
            PhotosPicker(selection: $selectedPhoto, matching: .images) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(DS.cream)
                        .frame(width: 38, height: 38)
                    Image(systemName: "photo")
                        .font(.system(size: 13))
                        .foregroundStyle(DS.ink)
                }
            }
            .buttonStyle(.plain)

            ExpandingTextEditor(text: $inputText, placeholder: "throw something in…") {
                submitText()
            }

            if !inputText.isEmpty {
                Button { submitText() } label: {
                    Text("IN")
                        .font(DS.mono(9))
                        .foregroundStyle(Color(hex: "F6F4EF"))
                        .tracking(0.7)
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .background(DS.ink)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(DS.bg)
        .overlay(alignment: .top) {
            Rectangle().fill(DS.rule).frame(height: 1)
        }
        .animation(.easeInOut(duration: 0.15), value: inputText.isEmpty)
    }

    // MARK: - Actions

    private func submitText() {
        guard !inputText.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        appState.addTextItem(inputText)
        inputText = ""
    }

    private func startRecording() async {
        let granted = await AVAudioApplication.requestRecordPermission()
        guard granted else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bin_voice_\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .default)
            try session.setActive(true)
            let recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder.record()
            audioRecorder = recorder
            audioFileURL = url
            isRecording = true
            recordingSeconds = 0
            Task {
                while isRecording {
                    try? await Task.sleep(for: .seconds(1))
                    if isRecording { recordingSeconds += 1 }
                }
            }
        } catch {
            // Microphone unavailable — fail silently
        }
    }

    private func stopRecording() {
        audioRecorder?.stop()
        audioRecorder = nil
        isRecording = false
        guard let url = audioFileURL else { return }
        audioFileURL = nil
        if let data = try? Data(contentsOf: url) {
            appState.addVoiceItem(audioData: data, mimeType: "audio/m4a")
        }
        try? FileManager.default.removeItem(at: url)
    }

    private func createReminder(for item: BinItem) async {
        let store = EKEventStore()
        let status = EKEventStore.authorizationStatus(for: .reminder)
        let granted: Bool
        if status == .notDetermined {
            granted = (try? await store.requestFullAccessToReminders()) ?? false
        } else {
            granted = status == .fullAccess
        }
        guard granted else { return }
        let reminder = EKReminder(eventStore: store)
        reminder.title = item.displayText
        reminder.calendar = store.defaultCalendarForNewReminders()
        if let date = item.reminderDate {
            reminder.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            reminder.addAlarm(EKAlarm(absoluteDate: date))
        }
        try? store.save(reminder, commit: true)
    }

    private func determineMimeType(item: PhotosPickerItem) -> String {
        if item.supportedContentTypes.contains(where: { $0.identifier == "public.png" }) { return "image/png" }
        if item.supportedContentTypes.contains(where: { $0.identifier == "public.webp" }) { return "image/webp" }
        if item.supportedContentTypes.contains(where: { $0.identifier == "public.heic" }) { return "image/heic" }
        return "image/jpeg"
    }
}

// MARK: - Expanding text editor

struct ExpandingTextEditor: View {
    @Binding var text: String
    let placeholder: String
    let onSubmit: () -> Void

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .font(DS.sans(13))
            .foregroundStyle(DS.ink)
            .tint(DS.ink)
            .lineLimit(1...5)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(DS.rule, lineWidth: 1)
            )
            .onSubmit { onSubmit() }
    }
}

// MARK: - Recording overlay

struct RecordingOverlay: View {
    let seconds: Int
    let onStop: () -> Void

    var timeString: String {
        "\(String(format: "%02d", seconds / 60)):\(String(format: "%02d", seconds % 60))"
    }

    var body: some View {
        ZStack {
            Color(hex: "0C0B09").opacity(0.97).ignoresSafeArea()

            VStack(spacing: 0) {
                Text("RECORDING")
                    .font(DS.mono(9))
                    .foregroundStyle(DS.accent)
                    .tracking(1.2)
                    .padding(.bottom, 32)

                WaveformView()
                    .frame(height: 52)
                    .padding(.bottom, 28)

                Text(timeString)
                    .font(DS.serif(38))
                    .fontWeight(.semibold)
                    .foregroundStyle(Color(hex: "F6F4EF"))
                    .monospacedDigit()
                    .padding(.bottom, 4)

                Text("tap to stop")
                    .font(DS.sans(11))
                    .foregroundStyle(Color(hex: "5C5A55"))
                    .padding(.bottom, 44)

                Button(action: onStop) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(DS.accent)
                            .frame(width: 60, height: 60)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(hex: "F6F4EF"))
                            .frame(width: 16, height: 16)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct WaveformView: View {
    @State private var heights: [CGFloat] = (0..<20).map { _ in CGFloat.random(in: 10...52) }

    var body: some View {
        TimelineView(.animation) { _ in
            HStack(alignment: .center, spacing: 3) {
                ForEach(0..<20, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(DS.accent)
                        .frame(width: 2.5, height: heights[i])
                }
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                heights = (0..<20).map { _ in CGFloat.random(in: 10...52) }
            }
        }
    }
}

// MARK: - Reminder routing sheet

struct ReminderSheet: View {
    let item: BinItem
    let onDismiss: (String) -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(hex: "0C0B09").opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture { onDismiss("skip") }

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Circle().fill(DS.accent).frame(width: 6, height: 6)
                    Text("BIN DETECTED A REMINDER")
                        .font(DS.mono(9))
                        .foregroundStyle(DS.muted)
                        .tracking(1.0)
                }
                .padding(.bottom, 18)

                VStack(alignment: .leading, spacing: 6) {
                    Text(item.displayText)
                        .font(DS.sans(13))
                        .foregroundStyle(DS.ink)
                        .lineSpacing(4)
                    if let date = item.entities.first {
                        Text("detected date: \(date)")
                            .font(DS.mono(8))
                            .foregroundStyle(DS.muted)
                    }
                }
                .padding(14)
                .background(DS.cream)
                .overlay(alignment: .leading) {
                    Rectangle().fill(DS.accent).frame(width: 2)
                }
                .padding(.bottom, 16)

                Text("Add this to your native Reminders app?")
                    .font(DS.sans(12))
                    .foregroundStyle(DS.muted)
                    .lineSpacing(4)
                    .padding(.bottom, 18)

                VStack(spacing: 8) {
                    sheetButton("Yes, just this time",         bg: .clear,  fg: DS.ink,  border: DS.ink)   { onDismiss("once") }
                    sheetButton("Always create automatically", bg: DS.ink,  fg: Color(hex: "F6F4EF"), border: DS.ink, note: "saves a setting") { onDismiss("always") }
                    sheetButton("Skip for now",                bg: .clear,  fg: DS.muted, border: DS.rule)  { onDismiss("skip") }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 36)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.bg)
            .overlay(alignment: .top) {
                Rectangle().fill(DS.ink).frame(height: 2)
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func sheetButton(_ label: String, bg: Color, fg: Color, border: Color, note: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(label).font(DS.sans(13)).foregroundStyle(fg)
                Spacer()
                if let note {
                    Text(note).font(DS.mono(8)).foregroundStyle(fg.opacity(0.6))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(bg)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Search sheet

struct SearchSheet: View {
    @Environment(AppState.self) private var appState
    let onClose: () -> Void
    let onDetail: (BinItem) -> Void

    @State private var query: String = ""
    @State private var results: [BinItem] = []
    @State private var recentSearches: [String] = []
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            DS.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14))
                        .foregroundStyle(DS.muted)
                    TextField("Search\u{2026}", text: $query)
                        .font(DS.sans(14))
                        .foregroundStyle(DS.ink)
                        .focused($focused)
                    Button("Cancel") { onClose() }
                        .font(DS.mono(9))
                        .foregroundStyle(DS.muted)
                        .tracking(0.6)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(DS.rule).frame(height: 1)
                }

                if query.isEmpty {
                    VStack(spacing: 8) {
                        Text("RECENT SEARCHES")
                            .font(DS.mono(8))
                            .foregroundStyle(DS.muted)
                            .tracking(1.0)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 20)
                            .padding(.top, 20)
                        if recentSearches.isEmpty {
                            Text("No recent searches.")
                                .font(DS.sans(13))
                                .foregroundStyle(DS.muted)
                                .padding(.horizontal, 20)
                        } else {
                            ForEach(recentSearches, id: \.self) { term in
                                Button { query = term } label: {
                                    Text(term)
                                        .font(DS.sans(13))
                                        .foregroundStyle(DS.ink)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 20)
                                        .padding(.vertical, 8)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            if results.isEmpty {
                                Text("No results for \u{201C}\(query)\u{201D}")
                                    .font(DS.sans(13))
                                    .foregroundStyle(DS.muted)
                                    .padding(20)
                            } else {
                                ForEach(results) { item in
                                    FeedCard(item: item)
                                        .padding(.horizontal, 20)
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            onClose()
                                            onDetail(item)
                                        }
                                }
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            focused = true
            Task { recentSearches = (try? await APIService.shared.fetchRecentSearches()) ?? [] }
        }
        .onChange(of: query) { _, newQuery in
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                guard query == newQuery, !newQuery.isEmpty else { return }
                results = (try? await APIService.shared.search(newQuery)) ?? []
            }
        }
    }
}
