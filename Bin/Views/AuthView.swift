import SwiftUI
import AuthenticationServices

struct AuthView: View {
    @Environment(AuthService.self) private var auth

    @State private var isSignUp: Bool = false
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var isLoading: Bool = false
    @State private var errorMessage: String? = nil

    var body: some View {
        ZStack {
            Color(hex: "0C0B09").ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // Logo
                Text("Bin")
                    .font(DS.serif(52, italic: true))
                    .fontWeight(.bold)
                    .foregroundStyle(Color(hex: "F6F4EF"))
                    .tracking(-0.5)
                    .padding(.bottom, 6)

                Text("capture everything. forget nothing.")
                    .font(DS.sans(12))
                    .foregroundStyle(Color(hex: "5C5A55"))
                    .padding(.bottom, 52)

                // Apple Sign-In
                SignInWithAppleButton(isSignUp ? .signUp : .signIn) { request in
                    request.requestedScopes = [.email]
                } onCompletion: { result in
                    handleAppleResult(result)
                }
                .signInWithAppleButtonStyle(.white)
                .frame(height: 44)
                .cornerRadius(4)
                .padding(.horizontal, 24)
                .padding(.bottom, 20)

                // Divider
                HStack(spacing: 12) {
                    Rectangle().fill(Color(hex: "2A2826")).frame(height: 1)
                    Text("OR").font(DS.mono(8)).foregroundStyle(Color(hex: "5C5A55")).tracking(1.0)
                    Rectangle().fill(Color(hex: "2A2826")).frame(height: 1)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)

                // Email / password fields
                VStack(spacing: 10) {
                    TextField("Email", text: $email)
                        .font(DS.sans(14))
                        .foregroundStyle(Color(hex: "F6F4EF"))
                        .tint(Color(hex: "F6F4EF"))
                        .autocapitalization(.none)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: "2A2826"), lineWidth: 1))

                    SecureField("Password", text: $password)
                        .font(DS.sans(14))
                        .foregroundStyle(Color(hex: "F6F4EF"))
                        .tint(Color(hex: "F6F4EF"))
                        .textContentType(isSignUp ? .newPassword : .password)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: "2A2826"), lineWidth: 1))
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 14)

                // Error message
                if let error = errorMessage {
                    Text(error)
                        .font(DS.sans(12))
                        .foregroundStyle(DS.accent)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 12)
                }

                // Primary action button
                Button {
                    Task { await submitEmailPassword() }
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 4).fill(Color(hex: "F6F4EF"))
                        if isLoading {
                            ProgressView().tint(Color(hex: "0C0B09"))
                        } else {
                            Text(isSignUp ? "CREATE ACCOUNT" : "SIGN IN")
                                .font(DS.mono(9))
                                .foregroundStyle(Color(hex: "0C0B09"))
                                .tracking(0.8)
                        }
                    }
                    .frame(height: 44)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
                .disabled(isLoading)

                // Toggle sign-in / sign-up
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        isSignUp.toggle()
                        errorMessage = nil
                    }
                } label: {
                    Text(isSignUp ? "Already have an account? SIGN IN" : "No account? CREATE ONE")
                        .font(DS.mono(8.5))
                        .foregroundStyle(Color(hex: "5C5A55"))
                        .tracking(0.4)
                }
                .buttonStyle(.plain)

                Spacer()
            }
        }
    }

    // MARK: - Actions

    private func submitEmailPassword() async {
        guard !email.trimmingCharacters(in: .whitespaces).isEmpty,
              !password.isEmpty else {
            errorMessage = "Enter your email and password."
            return
        }
        isLoading = true
        errorMessage = nil
        do {
            if isSignUp {
                try await auth.signUp(email: email, password: password)
            } else {
                try await auth.signIn(email: email, password: password)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func handleAppleResult(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let auth):
            guard let cred = auth.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = cred.identityToken,
                  let token = String(data: tokenData, encoding: .utf8) else {
                errorMessage = "Apple Sign-In failed — missing identity token."
                return
            }
            Task {
                isLoading = true
                do {
                    try await self.auth.signInWithApple(identityToken: token)
                } catch {
                    errorMessage = error.localizedDescription
                }
                isLoading = false
            }
        case .failure(let error):
            // User cancelled (.canceled) is silent; other errors surface
            let nsError = error as NSError
            if nsError.code != ASAuthorizationError.canceled.rawValue {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#Preview {
    AuthView().environment(AuthService())
}
