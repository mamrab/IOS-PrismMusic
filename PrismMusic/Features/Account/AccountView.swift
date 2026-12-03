import SwiftUI

struct AccountView: View {
    @Environment(AppState.self) private var app
    
    enum AuthMode {
        case login, register
    }
    @State private var authMode: AuthMode = .login
    @State private var usernameDraft: String = ""
    @State private var passwordDraft: String = ""
    @State private var isAuthenticating = false
    @State private var authError: String = ""
    @State private var syncFlash = false
    @State private var showCheckoutSheet = false

    var body: some View {
        NavigationStack {
            ZStack {
                ImmersiveBackground()
                    .ignoresSafeArea()

                if app.settings.isLoggedIn {
                    ProfileView(userId: app.settings.userId)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            ViewHeader(title: "Аккаунт", meta: "Войдите или зарегистрируйтесь")

                            SegmentedTabs(
                                tabs: [
                                    SegmentedTab(id: AuthMode.login, label: "Вход"),
                                    SegmentedTab(id: AuthMode.register, label: "Регистрация")
                                ],
                                selection: $authMode
                            )
                            .padding(.bottom, 16)

                            authCard
                                .padding(.horizontal, Theme.Layout.screenInset)
                        }
                        .padding(.top, 12)
                        .padding(.bottom, Theme.Layout.bottomClearance)
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .navigationBarHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showCheckoutSheet) {
                PlategaCheckoutView()
            }
            .navigationDestination(for: Album.self) { album in
                PlaylistDetailView(album: album)
            }
            .navigationDestination(for: ArtistDestination.self) { dest in
                ArtistView(destination: dest)
            }
        }
    }

    private var canSubmit: Bool {
        !usernameDraft.isEmpty && !passwordDraft.isEmpty && !isAuthenticating
    }

    private var authCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Имя пользователя")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.Palette.textSecondary)
                TextField("username", text: $usernameDraft)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(.username)
                    .authFieldStyle()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Пароль")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.Palette.textSecondary)
                SecureField("••••••••", text: $passwordDraft)
                    .textContentType(authMode == .login ? UITextContentType.password : UITextContentType.newPassword)
                    .authFieldStyle()
                    .onSubmit {
                        if canSubmit { performAuth() }
                    }
            }

            if !authError.isEmpty {
                Text(authError)
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(Theme.Palette.destructive)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                performAuth()
            } label: {
                ZStack {
                    if isAuthenticating {
                        ProgressView()
                            .tint(Theme.Palette.background)
                    } else {
                        Text(authMode == .login ? "Войти" : "Зарегистрироваться")
                            .font(.system(size: 15, weight: .semibold))
                    }
                }
                .foregroundStyle(Theme.Palette.background)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Capsule().fill(Theme.Palette.textPrimary))
                .opacity(usernameDraft.isEmpty || passwordDraft.isEmpty ? 0.5 : 1)
            }
            .buttonStyle(PressableStyle())
            .disabled(!canSubmit)
            .padding(.top, 4)
        }
        .prismCard(padding: Theme.Layout.cardInset + 2)
    }

    private func performAuth() {
        isAuthenticating = true
        authError = ""
        
        Task {
            do {
                let response: UserResponse
                if authMode == .login {
                    response = try await app.api.login(
                        username: usernameDraft.trimmingCharacters(in: .whitespacesAndNewlines),
                        password: passwordDraft
                    )
                } else {
                    response = try await app.api.register(
                        username: usernameDraft.trimmingCharacters(in: .whitespacesAndNewlines),
                        password: passwordDraft
                    )
                }
                
                // Success! Save details
                app.settings.userId = response.id
                app.settings.username = response.username
                if let role = response.role {
                    app.settings.role = role
                } else {
                    app.settings.role = "free"
                }
                if let serverYandexToken = response.token, !serverYandexToken.isEmpty {
                    app.settings.yandexToken = serverYandexToken
                }
                
                // Clear draft inputs
                usernameDraft = ""
                passwordDraft = ""
                authError = ""
                
                // Sync library likes
                await app.library.syncWithServer()
                
            } catch {
                if case APIError.httpStatus(let code, let preview) = error {
                    if let preview = preview,
                       let previewData = preview.data(using: .utf8),
                       let errObj = try? JSONSerialization.jsonObject(with: previewData) as? [String: Any],
                       let errMsg = errObj["error"] as? String {
                        authError = errMsg
                    } else {
                        authError = authMode == .login
                            ? "Не удалось войти (код \(code))"
                            : "Не удалось зарегистрироваться (код \(code))"
                    }
                } else {
                    authError = error.localizedDescription
                }
            }
            isAuthenticating = false
        }
    }
}

// MARK: - Field style

private extension View {
    func authFieldStyle() -> some View {
        self
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                    .fill(Theme.Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                    .strokeBorder(Theme.Palette.border, lineWidth: 0.5)
            )
            .foregroundStyle(Theme.Palette.textPrimary)
            .tint(Theme.Palette.textPrimary)
    }
}
