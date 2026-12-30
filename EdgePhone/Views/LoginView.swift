import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var api: APIClient

    @State private var showLoginForm = false
    @State private var appear = false
    @State private var pulseGlow = false

    @State private var username = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isLoading = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            RadialGradient(
                colors: [
                    AppConfig.accentCyan.opacity(pulseGlow ? 0.20 : 0.12),
                    AppConfig.accentBlue.opacity(0.08),
                    Color.clear
                ],
                center: .top,
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 3.5).repeatForever(autoreverses: true), value: pulseGlow)

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 16) {
                    EdgeLogoView(size: showLoginForm ? 64 : 88)
                        .shadow(color: AppConfig.accentCyan.opacity(0.35), radius: 22, y: 6)
                        .scaleEffect(appear ? 1 : 0.85)
                        .opacity(appear ? 1 : 0)

                    VStack(spacing: 6) {
                        Text("Edge Voice")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        Text(showLoginForm ? "Sign in to your Edge Networx account" : "Edge Networx Unified Voice")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.gray)
                    }
                    .opacity(appear ? 1 : 0)
                    .offset(y: appear ? 0 : 12)
                }
                .animation(.spring(response: 0.5, dampingFraction: 0.82), value: showLoginForm)

                Spacer()

                if showLoginForm {
                    loginFormView
                        .transition(.asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal: .move(edge: .bottom).combined(with: .opacity)
                        ))
                } else {
                    welcomeActionsView
                        .transition(.asymmetric(
                            insertion: .opacity,
                            removal: .move(edge: .top).combined(with: .opacity)
                        ))
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 28)
        }
        .onAppear {
            withAnimation(.spring(response: 0.65, dampingFraction: 0.82)) {
                appear = true
            }
            pulseGlow = true
        }
    }

    private var welcomeActionsView: some View {
        VStack(spacing: 14) {
            Button {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.84)) {
                    errorMessage = nil
                    showLoginForm = true
                }
            } label: {
                Text("Log in")
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [AppConfig.accentBlue, AppConfig.accentCyan],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .shadow(color: AppConfig.accentCyan.opacity(0.32), radius: 14, y: 6)
            }
            .buttonStyle(ScalePressButtonStyle())

            VStack(spacing: 4) {
                Text("By continuing, you agree to Edge Networx's")
                    .font(.caption2)
                    .foregroundStyle(.gray)
                Text("Terms of Service & Privacy Policy")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(AppConfig.accentCyan)
            }
            .padding(.top, 14)
        }
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 20)
    }

    private var loginFormView: some View {
        VStack(spacing: 14) {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "person.fill")
                        .foregroundStyle(AppConfig.accentCyan)
                        .frame(width: 20)
                    TextField("Username or Email", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(.white)
                }
                .padding(15)
                .liquidGlassCapsule()

                HStack(spacing: 12) {
                    Image(systemName: "lock.fill")
                        .foregroundStyle(AppConfig.accentCyan)
                        .frame(width: 20)
                    SecureField("Password", text: $password)
                        .foregroundStyle(.white)
                }
                .padding(15)
                .liquidGlassCapsule()
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            Button {
                Task { await signIn() }
            } label: {
                Group {
                    if isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Text("Sign In")
                            .font(.headline.weight(.semibold))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    LinearGradient(
                        colors: [AppConfig.accentBlue, AppConfig.accentCyan],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .foregroundStyle(.white)
                .clipShape(Capsule())
                .shadow(color: AppConfig.accentCyan.opacity(0.32), radius: 14, y: 6)
            }
            .buttonStyle(ScalePressButtonStyle())
            .disabled(isLoading || username.isEmpty || password.isEmpty)

            Button("Back") {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.85)) {
                    errorMessage = nil
                    showLoginForm = false
                }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.gray)
            .padding(.vertical, 8)
        }
    }

    private func signIn() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            try await api.login(username: username, password: password)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
