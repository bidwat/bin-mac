import SwiftUI

struct DigestView: View {
    @Environment(AppState.self) private var appState
    @State private var digestMode: DigestMode = .evening
    @State private var questionIndex: Int = 0

    enum DigestMode { case morning, evening }

    private var digestQuestions: [DigestQuestion] {
        let items = appState.items
        return [
            DigestQuestion(
                id: UUID(),
                itemRef: items.first { $0.type == .task } ?? items[0],
                question: "Is this note about the Trevor from your Figma thread?",
                options: ["Yes, same Trevor", "Different Trevor", "Skip"]
            ),
            DigestQuestion(
                id: UUID(),
                itemRef: items.first { $0.type == .reminder } ?? items[0],
                question: "Should I add this to your Reminders app?",
                options: ["Yes, remind me", "Already handled", "Skip"]
            ),
        ]
    }

    private var morningItems: [BinItem] {
        appState.items.filter { $0.actionability == .now }.prefix(3).map { $0 }
    }

    var body: some View {
        ZStack {
            DS.digestBg.ignoresSafeArea()
            VStack(spacing: 0) {
                digestHeader
                Divider().overlay(DS.digestRule).padding(.top, 14)
                ScrollView {
                    VStack(spacing: 0) {
                        if digestMode == .morning {
                            morningContent
                        } else {
                            eveningContent
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                }
            }
        }
        .onAppear { Task { await appState.loadDigest() } }
    }

    // MARK: - Header

    private var digestHeader: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(digestMode == .morning ? "Morning" : "Tonight")
                    .font(DS.serif(30, italic: true))
                    .fontWeight(.bold)
                    .foregroundStyle(DS.ink)
                    .tracking(-0.3)
                Text(digestMode == .morning ? "Your day ahead" : "Your evening check-in")
                    .font(DS.sans(12))
                    .foregroundStyle(DS.muted)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                Text(digestMode == .morning ? "8:00 AM" : "8:00 PM")
                    .font(DS.mono(8))
                    .foregroundStyle(DS.muted)
                    .tracking(0.8)
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        digestMode = digestMode == .morning ? .evening : .morning
                    }
                } label: {
                    Text("SWITCH TO \(digestMode == .morning ? "EVENING" : "MORNING")")
                        .font(DS.mono(7.5))
                        .foregroundStyle(DS.muted)
                        .tracking(0.6)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .stroke(DS.digestRule, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
    }

    // MARK: - Morning content

    private var morningContent: some View {
        VStack(spacing: 0) {
            // Summary paragraph
            VStack(alignment: .leading, spacing: 11) {
                Text("TODAY'S PRIORITIES")
                    .font(DS.mono(8))
                    .foregroundStyle(DS.muted)
                    .tracking(1.0)
                Text("Three things need your attention today. You have a reminder expiring tomorrow, two tasks marked NOW, and Julia came up again.")
                    .font(DS.serif(16, italic: true))
                    .foregroundStyle(DS.ink.opacity(0.8))
                    .lineSpacing(5)
            }
            .padding(.vertical, 18)
            .overlay(alignment: .bottom) {
                Rectangle().fill(DS.digestRule).frame(height: 1)
            }

            ForEach(morningItems) { item in
                digestItemRow(item)
            }
        }
    }

    // MARK: - Evening content

    private var eveningContent: some View {
        VStack(spacing: 0) {
            // Summary paragraph
            VStack(alignment: .leading, spacing: 11) {
                Text("SUMMARY")
                    .font(DS.mono(8))
                    .foregroundStyle(DS.muted)
                    .tracking(1.0)
                Text("You've been thinking about Bin a lot — four notes today, mostly around ambient capture. An idea from two weeks ago matches closely. Julia keeps coming up. Trevor still hasn't replied.")
                    .font(DS.serif(16, italic: true))
                    .foregroundStyle(DS.ink.opacity(0.8))
                    .lineSpacing(5)
            }
            .padding(.vertical, 18)
            .overlay(alignment: .bottom) {
                Rectangle().fill(DS.digestRule).frame(height: 1)
            }

            // Resurfaced items section header
            HStack {
                Text("RESURFACED")
                    .font(DS.mono(8))
                    .foregroundStyle(DS.muted)
                    .tracking(1.0)
                Spacer()
                Text("\(appState.digestItems.count) items")
                    .font(DS.mono(8))
                    .foregroundStyle(DS.muted)
            }
            .padding(.top, 14)
            .padding(.bottom, 2)

            if appState.digestItems.isEmpty {
                Text("All clear for tonight.")
                    .font(DS.serif(15, italic: true))
                    .foregroundStyle(DS.muted)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(appState.digestItems) { di in
                    resurfacedRow(di)
                }
            }

            // Clarifying questions
            let qs = digestQuestions
            if questionIndex < qs.count {
                let q = qs[questionIndex]
                VStack(spacing: 0) {
                    HStack {
                        Text("QUESTIONS")
                            .font(DS.mono(8))
                            .foregroundStyle(DS.muted)
                            .tracking(1.0)
                        Spacer()
                        Text("\(qs.count - questionIndex) left")
                            .font(DS.mono(8))
                            .foregroundStyle(DS.muted)
                    }
                    .padding(.top, 14)
                    .padding(.bottom, 2)

                    clarifyingQuestion(q)
                }
            }
        }
    }

    // MARK: - Row builders

    private func digestItemRow(_ item: BinItem) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                ActionDot(actionability: item.actionability)
                TypeLabel(type: item.type)
                Spacer()
                Text("\(item.ageText) ago")
                    .font(DS.mono(8))
                    .foregroundStyle(Color(hex: "B8B5AE"))
            }
            Text(item.displayText)
                .font(DS.sans(13.5))
                .foregroundStyle(DS.ink)
                .lineSpacing(4)
        }
        .padding(.vertical, 16)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.digestRule).frame(height: 1)
        }
    }

    private func resurfacedRow(_ item: DigestItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                ActionDot(actionability: item.actionability)
                TypeLabel(type: item.type)
                Spacer()
                Text("\(Int(item.score * 100))% score")
                    .font(DS.mono(8))
                    .foregroundStyle(Color(hex: "B8B5AE"))
            }
            .padding(.bottom, 9)

            Text(item.cleanedText)
                .font(DS.sans(13.5))
                .foregroundStyle(DS.ink)
                .lineSpacing(4)
                .padding(.bottom, 7)

            Text(item.reason)
                .font(DS.mono(8))
                .foregroundStyle(DS.muted)
                .tracking(0.2)
                .padding(.bottom, 12)

            HStack(spacing: 6) {
                ForEach(["DONE", "LATER", "DISMISS"], id: \.self) { action in
                    let isPrimary = action == "DONE"
                    Button {
                        withAnimation { appState.dismissDigestItem(item) }
                        if action != "DISMISS", let id = item.itemId {
                            let actionability = action == "DONE" ? "never" : "soon"
                            Task { try? await APIService.shared.updateItem(id: id, patch: ["actionability": actionability]) }
                        }
                    } label: {
                        Text(action)
                            .font(DS.mono(8))
                            .foregroundStyle(isPrimary ? DS.digestBg : DS.muted)
                            .tracking(0.6)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(isPrimary ? DS.ink : Color.clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(isPrimary ? DS.ink : DS.digestRule, lineWidth: 1)
                            )
                            .cornerRadius(3)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 16)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.digestRule).frame(height: 1)
        }
    }

    private func clarifyingQuestion(_ q: DigestQuestion) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Item reference block
            VStack(alignment: .leading, spacing: 4) {
                Text("RE: \(q.itemRef.type.label)")
                    .font(DS.mono(7.5))
                    .foregroundStyle(DS.muted)
                    .tracking(0.8)
                Text(q.itemRef.displayText)
                    .font(DS.sans(12))
                    .foregroundStyle(DS.ink)
                    .lineSpacing(3)
                    .lineLimit(2)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: "E6E0D4"))
            .overlay(alignment: .leading) {
                Rectangle().fill(DS.muted).frame(width: 2)
            }

            Text(q.question)
                .font(DS.sans(13.5))
                .foregroundStyle(DS.ink)
                .lineSpacing(4)

            VStack(spacing: 6) {
                ForEach(q.options, id: \.self) { opt in
                    Button {
                        Task { try? await APIService.shared.answerQuestion(id: q.id, answer: opt) }
                        withAnimation { questionIndex += 1 }
                    } label: {
                        Text(opt)
                            .font(DS.sans(13))
                            .foregroundStyle(DS.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(DS.digestRule, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 16)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.digestRule).frame(height: 1)
        }
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
    }
}
