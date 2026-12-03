//
//  SettingsView.swift
//  PrismMusic
//
//  Server, Yandex Music token, look, offline tracks and logs. Each change is
//  saved as it is made, like on the web settings page.
//

import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var app
    @State private var tokenDraft: String = ""
    @State private var showTokenInfo = false
    @State private var showDebugLogs = false
    @State private var isImporting = false
    @State private var isDownloadingAll = false
    @State private var showCheckoutSheet = false
    @State private var pendingServer: APIConfig.Server?

    var body: some View {
        NavigationStack {
            ZStack {
                ImmersiveBackground()
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ViewHeader(title: "Настройки")

                        VStack(alignment: .leading, spacing: Theme.Layout.sectionSpacing) {
                            serverSection
                            yandexSection
                            appearanceSection
                            offlineSection
                            debugSection
                            aboutSection
                        }
                        .padding(.horizontal, Theme.Layout.screenInset)
                    }
                    .padding(.bottom, Theme.Layout.bottomClearance)
                }
                .scrollIndicators(.hidden)
            }
            .navigationBarHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .alert("Токен Яндекс Музыки", isPresented: $showTokenInfo) {
                Button("Понятно", role: .cancel) {}
            } message: {
                Text("1. Откройте music.yandex.ru в браузере на компьютере.\n2. Инструменты разработчика → Application → Cookies → Session_id.\n3. Скопируйте значение и вставьте сюда.")
            }
            .confirmationDialog(
                "Переключиться на сервер «\(pendingServer?.label ?? "")»?",
                isPresented: Binding(get: { pendingServer != nil }, set: { if !$0 { pendingServer = nil } }),
                titleVisibility: .visible
            ) {
                Button("Переключиться") {
                    if let server = pendingServer { switchServer(to: server) }
                    pendingServer = nil
                }
                Button("Отмена", role: .cancel) { pendingServer = nil }
            } message: {
                Text("Аккаунт и медиатека на серверах могут отличаться.")
            }
            .sheet(isPresented: $showDebugLogs) {
                NavigationStack {
                    RealTimeLogsView(isPresented: $showDebugLogs)
                }
            }
            .sheet(isPresented: $showCheckoutSheet) {
                PlategaCheckoutView()
            }
        }
        .onAppear {
            tokenDraft = app.settings.yandexToken
        }
    }

    // MARK: - Server

    private var currentServer: APIConfig.Server? {
        APIConfig.server(for: app.settings.backendURL)
    }

    private var serverSection: some View {
        SettingsSection(title: "Сервер", footer: "На бете новые версии появляются раньше и чаще ломаются.") {
            ForEach(APIConfig.servers) { server in
                let selected = currentServer?.id == server.id
                Button {
                    if !selected { pendingServer = server }
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(server.label)
                                .font(Theme.Typography.body)
                                .foregroundStyle(Theme.Palette.textPrimary)
                            Text(server.host)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(Theme.Palette.textSecondary)
                        }
                        Spacer()
                        if selected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.Palette.textPrimary)
                        }
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if server.id != APIConfig.servers.last?.id {
                    SettingsDivider()
                }
            }
            if currentServer == nil {
                SettingsDivider()
                Text("Сейчас: \(app.settings.backendURL)")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .padding(.vertical, 10)
            }
        }
    }

    private func switchServer(to server: APIConfig.Server) {
        app.settings.backendURL = server.url
        HapticFeedback.notification(.success)
        NoticeCenter.shared.show("Сервер: \(server.label)")
        Task { await app.recommendations.refresh(client: app.api) }
    }

    // MARK: - Yandex

    private var tokenChanged: Bool {
        tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines) != app.settings.yandexToken
    }

    private var yandexSection: some View {
        SettingsSection(
            title: "Яндекс Музыка",
            footer: "Без токена треки из Яндекс Музыки не играют, SoundCloud и Spotify работают. Токен хранится в Keychain на этом iPhone и отправляется на сервер вместе с запросами."
        ) {
            SecureField("Токен", text: $tokenDraft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(Theme.Typography.body)
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.Palette.surface)
                )
                .foregroundStyle(Theme.Palette.textPrimary)
                .tint(Theme.Palette.textPrimary)
                .padding(.vertical, 10)

            HStack(spacing: 8) {
                Button("Где взять токен") { showTokenInfo = true }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.Palette.textSecondary)
                Spacer()
                if !app.settings.yandexToken.isEmpty && !tokenChanged {
                    Button("Удалить") {
                        tokenDraft = ""
                        app.settings.yandexToken = ""
                        NoticeCenter.shared.show("Токен удалён")
                    }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.Palette.destructive)
                }
                if tokenChanged {
                    Button("Сохранить") {
                        app.settings.yandexToken = tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        NoticeCenter.shared.show("Токен сохранён")
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.Palette.textPrimary)
                }
            }
            .padding(.bottom, 10)

            if !app.settings.yandexToken.isEmpty {
                SettingsDivider()
                SettingsButtonRow(
                    title: "Перенести лайки из Яндекс Музыки",
                    systemImage: "arrow.down.circle",
                    busy: isImporting,
                    action: importYandexLikes
                )
                .disabled(isImporting)
            }
        }
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        SettingsSection(title: "Внешний вид") {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Фон из обложки")
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Palette.textPrimary)
                    Text("Размытая обложка текущего трека за всеми экранами")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
                Spacer()
                if app.settings.isPremium {
                    Toggle("Фон из обложки", isOn: Binding(
                        get: { app.settings.immersiveMode },
                        set: { app.settings.immersiveMode = $0 }
                    ))
                    .labelsHidden()
                    .tint(app.accentColor == .white ? .emerald : app.accentColor)
                } else {
                    Button("Premium") { showCheckoutSheet = true }
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .background(Capsule().fill(Theme.Palette.surfaceElevated))
                }
            }
            .padding(.vertical, 10)

            SettingsDivider()

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Акцент")
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Palette.textPrimary)
                    Spacer()
                    Text(selectedThemeLabel)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
                HStack(spacing: 12) {
                    ForEach(ThemeOption.allCases) { option in
                        let isSelected = app.settings.accentTheme == option.rawValue || (option == .adaptive && app.settings.accentTheme == "dynamic")
                        Button {
                            withAnimation(Theme.Motion.snap) {
                                app.settings.accentTheme = option.rawValue
                            }
                            HapticFeedback.impact(.light)
                        } label: {
                            Circle()
                                .fill(option.gradientOrColor)
                                .frame(width: 26, height: 26)
                                .padding(3)
                                .overlay(
                                    Circle().strokeBorder(Theme.Palette.textPrimary, lineWidth: isSelected ? 2 : 0)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(option.label)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
            .padding(.vertical, 10)
        }
    }

    // MARK: - Offline

    private var offlineSection: some View {
        let count = app.downloadStore.downloadedTracks.count
        let downloadingCount = app.downloadStore.downloadingTrackIDs.count
        let busy = isDownloadingAll || downloadingCount > 0
        return SettingsSection(
            title: "Без интернета",
            footer: "Скачанные треки играют из Медиатеки, когда нет сети."
        ) {
            HStack {
                Text("Скачано")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Palette.textPrimary)
                Spacer()
                Text(count == 0 ? "ничего" : "\(count) \(pluralRu(count, "трек", "трека", "треков"))")
                    .font(.system(size: 14).monospacedDigit())
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
            .padding(.vertical, 12)

            if busy {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small).tint(Theme.Palette.textSecondary)
                    Text(downloadingCount > 0 ? "Скачивается: \(downloadingCount)" : "Готовим загрузку…")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
                .padding(.bottom, 10)
            }

            SettingsDivider()
            SettingsButtonRow(title: "Скачать любимые треки", systemImage: "arrow.down.to.line") {
                downloadAllTracks()
            }
            .disabled(!app.networkMonitor.isConnected || busy)

            SettingsDivider()
            SettingsButtonRow(title: "Удалить скачанное", systemImage: "trash", destructive: true) {
                app.downloadStore.deleteAllTracks()
                NoticeCenter.shared.show("Скачанные треки удалены")
            }
            .disabled(count == 0 || busy)
        }
    }

    // MARK: - Debug

    private var debugSection: some View {
        SettingsSection(title: "Отладка") {
            SettingsButtonRow(title: "Логи", systemImage: "doc.text.magnifyingglass") {
                showDebugLogs = true
            }
            SettingsDivider()
            SettingsButtonRow(title: "Очистить логи", systemImage: "trash", destructive: true) {
                DebugLogger.shared.clearLogs()
                NoticeCenter.shared.show("Логи очищены")
            }
        }
    }

    private var aboutSection: some View {
        SettingsSection(title: "О приложении") {
            HStack {
                Text("Версия")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Palette.textPrimary)
                Spacer()
                Text(appVersion)
                    .font(.system(size: 14, design: .monospaced))
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
            .padding(.vertical, 12)
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? version : "\(version) (\(build))"
    }

    // MARK: - Actions

    private func importYandexLikes() {
        isImporting = true
        let userId = app.settings.isLoggedIn ? app.settings.userId : nil
        Task {
            do {
                let response = try await app.api.importYandexLikes(userId: userId)
                let count = app.library.importYandexTracks(response.importedLikes)
                NoticeCenter.shared.show(
                    count == 0
                        ? "Новых лайков нет"
                        : "Перенесено: \(count) \(pluralRu(count, "трек", "трека", "треков"))"
                )
            } catch {
                NoticeCenter.shared.show("Не удалось перенести лайки", isError: true)
            }
            isImporting = false
        }
    }

    private func downloadAllTracks() {
        guard app.networkMonitor.isConnected else { return }
        isDownloadingAll = true
        Task {
            await app.downloadStore.downloadAll(tracks: app.library.likedTracks)
            isDownloadingAll = false
        }
    }

    private var selectedThemeLabel: String {
        if app.settings.accentTheme == "dynamic" {
            return ThemeOption.adaptive.label
        }
        return ThemeOption(rawValue: app.settings.accentTheme)?.label ?? ThemeOption.adaptive.label
    }
}

// MARK: - Building blocks

/// Titled card of rows, the iOS version of the web settings section.
struct SettingsSection<Content: View>: View {
    let title: String
    var footer: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.Palette.textPrimary)
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .padding(.horizontal, Theme.Layout.cardInset)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .prismGlass(cornerRadius: Theme.Layout.cornerLarge)
            if let footer {
                Text(footer)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .padding(.horizontal, 4)
            }
        }
    }
}

struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.Palette.border)
            .frame(height: 0.5)
    }
}

struct SettingsButtonRow: View {
    let title: String
    let systemImage: String
    var destructive: Bool = false
    var busy: Bool = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 15))
                    .frame(width: 22)
                Text(title)
                    .font(Theme.Typography.body)
                Spacer()
                if busy {
                    ProgressView().controlSize(.small).tint(Theme.Palette.textSecondary)
                }
            }
            .foregroundStyle(destructive ? Theme.Palette.destructive : Theme.Palette.textPrimary)
            .opacity(isEnabled ? 1 : 0.4)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Russian plural form: 1 трек, 2 трека, 5 треков.
func pluralRu(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
    let mod10 = abs(n) % 10
    let mod100 = abs(n) % 100
    if mod10 == 1 && mod100 != 11 { return one }
    if (2...4).contains(mod10) && !(12...14).contains(mod100) { return few }
    return many
}

// MARK: - Theme Option Model

enum ThemeOption: String, CaseIterable, Identifiable {
    case monochrome, emerald, amethyst, azure, sunset, adaptive

    var id: String { rawValue }

    var label: String {
        switch self {
        case .monochrome: return "Монохром"
        case .emerald: return "Изумруд"
        case .amethyst: return "Аметист"
        case .azure: return "Лазурь"
        case .sunset: return "Закат"
        case .adaptive: return "По источнику трека"
        }
    }

    var gradientOrColor: AnyShapeStyle {
        switch self {
        case .monochrome:
            return AnyShapeStyle(Color.gray)
        case .emerald:
            return AnyShapeStyle(Color.emerald)
        case .amethyst:
            return AnyShapeStyle(Color(red: 0.64, green: 0.44, blue: 0.96))
        case .azure:
            return AnyShapeStyle(Color(red: 0.22, green: 0.63, blue: 0.95))
        case .sunset:
            return AnyShapeStyle(LinearGradient(colors: [.pink, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .adaptive:
            return AnyShapeStyle(LinearGradient(colors: [.orange, .yellow, .emerald], startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }
}

// MARK: - Real Time Logs View
struct RealTimeLogsView: View {
    @Binding var isPresented: Bool
    @State private var logsContent = ""
    @State private var timer: Timer? = nil

    var body: some View {
        ScrollView {
            ScrollViewReader { proxy in
                Text(logsContent)
                    .font(.system(size: 10, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .id("logsText")
                    .onChange(of: logsContent) {
                        withAnimation {
                            proxy.scrollTo("logsText", anchor: .bottom)
                        }
                    }
            }
        }
        .navigationTitle("Логи")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Закрыть") { isPresented = false }
            }
        }
        .onAppear {
            loadLogs()
            // Refresh logs every second
            timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                DispatchQueue.main.async {
                    loadLogs()
                }
            }
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
        }
    }

    private func loadLogs() {
        let content = DebugLogger.shared.readLogs()
        if content != logsContent {
            logsContent = content
        }
    }
}
