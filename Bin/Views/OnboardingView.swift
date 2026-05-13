import SwiftUI

struct OnboardingView: View {
    @Environment(AppState.self) private var appState
    @State private var step: Int = -1   // -1 = splash
    @State private var textAnswer: String = ""
    @State private var processing: Bool = false

    private var question: OnboardingQuestion? {
        guard step >= 0, step < onboardingQuestions.count else { return nil }
        return onboardingQuestions[step]
    }

    var body: some View {
        if processing {
            processingView
        } else if step == -1 {
            splashView
        } else {
            questionView
        }
    }

    // MARK: - Splash

    private var splashView: some View {
        ZStack {
            Color(hex: "0C0B09").ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Bin")
                        .font(DS.serif(52, italic: true))
                        .fontWeight(.bold)
                        .foregroundStyle(Color(hex: "F6F4EF"))
                    Text("For people who have great ideas — and lose them. We'll ask you five quick questions so Bin can start working for you from day one.")
                        .font(DS.sans(16))
                        .foregroundStyle(DS.muted)
                        .lineSpacing(6)
                        .frame(maxWidth: 280, alignment: .leading)
                }
                Spacer()
                VStack(spacing: 14) {
                    Button {
                        withAnimation(.easeOut(duration: 0.3)) {
                            step = 0
                        }
                    } label: {
                        Text("GET STARTED")
                            .font(DS.mono(11))
                            .foregroundStyle(Color(hex: "F6F4EF"))
                            .tracking(1.0)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(DS.accent)
                            .cornerRadius(3)
                    }
                    Text("5 questions · under a minute")
                        .font(DS.mono(8))
                        .foregroundStyle(Color(hex: "3A3835"))
                        .tracking(0.6)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 80)
            .padding(.bottom, 52)
        }
    }

    // MARK: - Question

    private var questionView: some View {
        ZStack {
            DS.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                // Progress bar
                HStack(spacing: 4) {
                    ForEach(0..<onboardingQuestions.count, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(i <= step ? DS.ink : DS.rule)
                            .frame(height: 2)
                            .animation(.easeInOut(duration: 0.3), value: step)
                    }
                }
                .padding(.bottom, 40)

                Text("\(step + 1) OF \(onboardingQuestions.count)")
                    .font(DS.mono(9))
                    .foregroundStyle(DS.muted)
                    .tracking(1.0)
                    .padding(.bottom, 16)

                if let q = question {
                    Text(q.question)
                        .font(DS.serif(24))
                        .fontWeight(.semibold)
                        .foregroundStyle(DS.ink)
                        .lineSpacing(4)
                        .padding(.bottom, 32)

                    switch q.kind {
                    case .options(let opts):
                        optionsList(opts)
                    case .text(let placeholder):
                        textInput(placeholder: placeholder)
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 70)
            .padding(.bottom, 40)
        }
        .transition(.asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        ))
    }

    private func optionsList(_ opts: [String]) -> some View {
        VStack(spacing: 8) {
            ForEach(opts, id: \.self) { opt in
                Button {
                    advance(answer: opt)
                } label: {
                    Text(opt)
                        .font(DS.sans(14))
                        .foregroundStyle(DS.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .stroke(DS.rule, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func textInput(placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(placeholder, text: $textAnswer, axis: .vertical)
                .font(DS.sans(14))
                .foregroundStyle(DS.ink)
                .lineLimit(4...6)
                .padding(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(DS.rule, lineWidth: 1)
                )

            Button {
                advance(answer: textAnswer.isEmpty ? "skipped" : textAnswer)
            } label: {
                Text(textAnswer.isEmpty ? "SKIP" : "CONTINUE")
                    .font(DS.mono(10))
                    .foregroundStyle(Color(hex: "F6F4EF"))
                    .tracking(0.8)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(DS.ink)
                    .cornerRadius(3)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Processing

    private var processingView: some View {
        ZStack {
            Color(hex: "0C0B09").ignoresSafeArea()
            VStack(spacing: 20) {
                Text("Building your profile…")
                    .font(DS.serif(26, italic: true))
                    .fontWeight(.semibold)
                    .foregroundStyle(Color(hex: "F6F4EF"))

                HStack(spacing: 5) {
                    ForEach(0..<3, id: \.self) { i in
                        AnimatedDot(delay: Double(i) * 0.3)
                    }
                }

                Text("ANALYSING YOUR ANSWERS")
                    .font(DS.mono(9))
                    .foregroundStyle(Color(hex: "4A4845"))
                    .tracking(1.0)
                    .padding(.top, 8)
            }
        }
    }

    // MARK: - Logic

    private func advance(answer: String) {
        textAnswer = ""
        Task {
            try? await APIService.shared.submitOnboardingAnswer(questionIndex: step, answer: answer)
        }
        if step >= onboardingQuestions.count - 1 {
            withAnimation { processing = true }
            Task {
                try? await Task.sleep(for: .seconds(2.2))
                appState.onboardingComplete = true
            }
        } else {
            withAnimation {
                step += 1
            }
        }
    }
}

private struct AnimatedDot: View {
    let delay: Double
    @State private var opacity: Double = 0.4

    var body: some View {
        Circle()
            .fill(DS.accent)
            .frame(width: 6, height: 6)
            .opacity(opacity)
            .onAppear {
                withAnimation(
                    .easeInOut(duration: 0.6)
                    .repeatForever(autoreverses: true)
                    .delay(delay)
                ) {
                    opacity = 1
                }
            }
    }
}
