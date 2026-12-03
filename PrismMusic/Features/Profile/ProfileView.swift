//
//  ProfileView.swift
//  PrismMusic
//
//  User profile, matching the web `profile-view.tsx`: banner, avatar and
//  name with a one-line summary, then the pinned track, recent plays, top
//  artists, badges (unlocked and counted by /api/user/profile/stats),
//  comments and, on your own profile, account actions.
//  The editor sheet sets avatar, banner, bio and the pinned track.
//

import SwiftUI
import PhotosUI

struct ProfileView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    let userId: String
    let isOwnProfile: Bool

    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showEditSheet = false
    @State private var isSyncing = false

    init(userId: String) {
        self.userId = userId
        // If it matches logged-in user, it's own profile
        self.isOwnProfile = true // Handled dynamically in view from app.settings
    }

    var body: some View {
        ZStack {
            Theme.Palette.background
                .ignoresSafeArea()

            if let stats = app.profile.stats {
                let isOwn = stats.id == app.settings.userId
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        profileBanner(stats)
                        profileHeader(stats, isOwn: isOwn)

                        VStack(alignment: .leading, spacing: Theme.Layout.sectionSpacing) {
                            if isOwn || stats.pinnedTrack != nil {
                                pinnedTrackSection(stats, isOwn: isOwn)
                            }

                            if let history = stats.recentHistory, !history.isEmpty {
                                recentHistorySection(history)
                            }

                            if let topArtists = stats.topArtists, !topArtists.isEmpty {
                                topArtistsSection(topArtists)
                            }

                            badgesSection(stats)

                            commentsSection(stats)

                            if isOwn {
                                accountActionsSection
                            }
                        }
                        .padding(.top, Theme.Layout.sectionSpacing)
                    }
                    .padding(.bottom, Theme.Layout.bottomClearance)
                }
                .ignoresSafeArea(edges: .top)
                .scrollIndicators(.hidden)
                .refreshable {
                    await app.profile.fetchProfile(client: app.api, userId: userId)
                }
            } else if app.profile.isLoading {
                LoadingStateView()
            } else if let error = app.profile.errorMessage {
                EmptyStateView(systemImage: "exclamationmark.circle", title: "Не удалось загрузить профиль", message: error) {
                    Button {
                        Task {
                            await app.profile.fetchProfile(client: app.api, userId: userId)
                        }
                    } label: {
                        Text("Повторить")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.Palette.textPrimary)
                            .padding(.horizontal, 16)
                            .frame(height: 36)
                            .background(Capsule().fill(Theme.Palette.surfaceElevated))
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
        .navigationBarHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showEditSheet) {
            EditProfileSheet(stats: app.profile.stats)
        }
        .task {
            await app.profile.fetchProfile(client: app.api, userId: userId)
        }
    }

    // MARK: - Media URL Resolver

    private func resolveMediaURL(_ pathOrUrl: String?) -> URL? {
        guard let str = pathOrUrl?.trimmingCharacters(in: .whitespacesAndNewlines), !str.isEmpty else { return nil }
        if str.starts(with: "http://") || str.starts(with: "https://") {
            return URL(string: str)
        }
        let stored = UserDefaults.standard.string(forKey: "prism.backendURL") ?? ""
        let backend = stored.isEmpty ? APIConfig.defaultBackendURL : stored
        var cleanBackend = backend.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanBackend.hasSuffix("/") {
            cleanBackend.removeLast()
        }
        let cleanPath = str.starts(with: "/") ? str : "/\(str)"
        return URL(string: "\(cleanBackend)\(cleanPath)")
    }

    /// Public link to the profile on the server chosen in Settings.
    private func profileShareURL(_ id: String) -> String {
        var base = app.settings.backendURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if base.isEmpty { base = APIConfig.defaultBackendURL }
        while base.hasSuffix("/") { base.removeLast() }
        let encodedId = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        return "\(base)/user-profile/\(encodedId)"
    }

    // MARK: - Banner & header

    private func profileBanner(_ stats: ProfileStats) -> some View {
        ZStack {
            bannerBackground(stats.bannerUrl)
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .clipped()

            LinearGradient(
                colors: [Theme.Palette.background.opacity(0), Theme.Palette.background],
                startPoint: UnitPoint(x: 0.5, y: 0.35),
                endPoint: .bottom
            )
        }
        .frame(height: 200)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func bannerBackground(_ bannerUrl: String?) -> some View {
        if let url = resolveMediaURL(bannerUrl) {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image
                        .resizable()
                        .scaledToFill()
                } else {
                    Theme.Palette.muted
                }
            }
        } else {
            LinearGradient(
                colors: [Theme.Palette.muted, Theme.Palette.card],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private func profileHeader(_ stats: ProfileStats, isOwn: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Theme.Palette.muted
                if let url = resolveMediaURL(stats.avatarUrl) {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            avatarPlaceholder
                        }
                    }
                } else {
                    avatarPlaceholder
                }
            }
            .frame(width: 88, height: 88)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Theme.Palette.background, lineWidth: 3))
            .padding(.top, -48)

            if let role = stats.role, role != "user", !role.isEmpty {
                Text(role.lowercased())
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .padding(.horizontal, 8)
                    .frame(height: 20)
                    .background(Capsule().fill(Theme.Palette.surfaceElevated))
                    .padding(.top, 12)
            }

            Text(stats.username)
                .font(Theme.Typography.largeTitle)
                .tracking(-0.4)
                .foregroundStyle(Theme.Palette.textPrimary)
                .lineLimit(1)
                .padding(.top, 8)

            if let bio = stats.bio, !bio.isEmpty {
                Text(bio)
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .lineLimit(3)
                    .padding(.top, 4)
            }

            Text(summaryLine(stats))
                .font(.system(size: 13))
                .foregroundStyle(Theme.Palette.textSecondary)
                .padding(.top, 8)

            HStack(spacing: 8) {
                if isOwn {
                    PillIconButton(systemImage: "pencil", label: "Редактировать") {
                        showEditSheet = true
                    }
                }
                PillIconButton(systemImage: "square.and.arrow.up") {
                    UIPasteboard.general.string = profileShareURL(stats.id)
                    NoticeCenter.shared.show("Ссылка скопирована")
                }
                .accessibilityLabel("Скопировать ссылку на профиль")
            }
            .padding(.top, 16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Layout.screenInset)
    }

    private var avatarPlaceholder: some View {
        Image(systemName: "person.fill")
            .font(.system(size: 34))
            .foregroundStyle(Theme.Palette.textTertiary)
    }

    /// "С нами с декабря 2025 · 1 234 прослушивания · 56 в любимых · 3 плейлиста"
    private func summaryLine(_ stats: ProfileStats) -> String {
        var parts: [String] = []
        if let since = formattedDate(stats.memberSince) {
            parts.append("С нами с \(since)")
        }
        parts.append("\(stats.tracksListened) \(pluralRu(stats.tracksListened, "прослушивание", "прослушивания", "прослушиваний"))")
        parts.append("\(stats.likedTracks) в любимых")
        parts.append("\(stats.playlistCount) \(pluralRu(stats.playlistCount, "плейлист", "плейлиста", "плейлистов"))")
        return parts.joined(separator: " · ")
    }

    // MARK: - Pinned Track

    private func pinnedTrackSection(_ stats: ProfileStats, isOwn: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading("Любимый трек")

            Group {
                if let track = stats.pinnedTrack {
                    let isCurrent = app.audio.currentTrack?.id == track.id
                    let isPlaying = isCurrent && app.audio.isPlaying

                    HStack(spacing: 14) {
                        CoverThumb(url: track.artworkURL, size: 64, cornerRadius: Theme.Layout.cornerMedium)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(track.title)
                                .font(Theme.Typography.body)
                                .foregroundStyle(isCurrent ? app.accentColor : Theme.Palette.textPrimary)
                                .lineLimit(1)

                            NavigationLink(value: ArtistDestination(id: track.id.components(separatedBy: ":").last ?? track.id, name: track.artist, source: track.source ?? .soundcloud)) {
                                Text(track.artist)
                                    .font(Theme.Typography.secondary)
                                    .foregroundStyle(Theme.Palette.textSecondary)
                                    .lineLimit(1)
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer(minLength: 8)

                        Button {
                            if isCurrent {
                                app.audio.togglePlay()
                            } else {
                                app.audio.play(queue: [track], startAt: 0)
                            }
                        } label: {
                            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.Palette.background)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(Theme.Palette.textPrimary))
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel(isPlaying ? "Пауза" : "Слушать")
                    }
                    .padding(Theme.Layout.cardInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .prismGlass(cornerRadius: Theme.Layout.cornerLarge)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Любимый трек не выбран")
                            .font(Theme.Typography.body)
                            .foregroundStyle(Theme.Palette.textPrimary)
                        if isOwn {
                            Text("Выберите его в редакторе профиля.")
                                .font(Theme.Typography.secondary)
                                .foregroundStyle(Theme.Palette.textSecondary)
                        }
                    }
                    .prismCard()
                }
            }
            .padding(.horizontal, Theme.Layout.screenInset)
        }
    }

    // MARK: - Recent History

    private func recentHistorySection(_ history: [RecentHistoryItem]) -> some View {
        let displayHistory = Array(history.prefix(5))
        let queue = displayHistory.map { $0.track }
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeading("Недавние прослушивания")

            VStack(spacing: 0) {
                ForEach(displayHistory, id: \.playedAt) { item in
                    let track = item.track
                    TrackRowView(
                        track: track,
                        isPlaying: app.audio.currentTrack?.id == track.id && app.audio.isPlaying,
                        onTap: {
                            app.audio.play(queue: queue, startAt: displayHistory.firstIndex(where: { $0.track.id == track.id }) ?? 0)
                        },
                        onLikeToggle: { app.library.toggleLike(track) },
                        liked: app.library.isLiked(track)
                    )
                }
            }
            .padding(.horizontal, Theme.Layout.screenInset)
        }
    }

    // MARK: - Badges

    private func badgesSection(_ stats: ProfileStats) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading(title: "Значки") {
                Text("\(stats.unlockedBadges.count) из \(badgeCatalog.count)")
                    .font(Theme.Typography.secondary.monospacedDigit())
                    .foregroundStyle(Theme.Palette.textSecondary)
            }

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                spacing: 8
            ) {
                ForEach(badgeCatalog) { badge in
                    badgeCell(badge, stats: stats)
                }
            }
            .padding(.horizontal, Theme.Layout.screenInset)
        }
    }

    private func badgeCell(_ badge: BadgeDetails, stats: ProfileStats) -> some View {
        let unlocked = stats.unlockedBadges.contains(badge.id)
        let progress = stats.badgeProgress?[badge.id]
        let isSubscription = badge.id == "prism_plus"
        let hint: String = {
            if isSubscription && !unlocked { return "Для подписчиков Prism Plus" }
            return badge.description
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: unlocked ? badge.iconName : "lock.fill")
                    .font(.system(size: unlocked ? 15 : 12, weight: .medium))
                    .foregroundStyle(unlocked ? Theme.Palette.textPrimary : Theme.Palette.textTertiary)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(unlocked ? Theme.Palette.surfaceElevated : Theme.Palette.surface))

                Text(badge.label)
                    .font(.system(size: 14, weight: unlocked ? .medium : .regular))
                    .foregroundStyle(unlocked ? Theme.Palette.textPrimary : Theme.Palette.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }

            Text(hint)
                .font(.system(size: 12))
                .foregroundStyle(Theme.Palette.textTertiary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            if !unlocked && !isSubscription, let progress, progress.target > 0 {
                HStack(spacing: 6) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Theme.Palette.surfaceElevated)
                            Capsule()
                                .fill(Theme.Palette.textSecondary)
                                .frame(width: geo.size.width * min(1, CGFloat(progress.current) / CGFloat(progress.target)))
                        }
                    }
                    .frame(height: 3)

                    Text("\(progress.current) из \(progress.target)")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(Theme.Palette.textTertiary)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                .fill(unlocked ? Theme.Palette.surface : Theme.Palette.card)
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: - Top Artists

    private func topArtistsSection(_ artists: [TopArtistItem]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading("Чаще всего слушает")

            VStack(spacing: 0) {
                ForEach(Array(artists.prefix(5).enumerated()), id: \.offset) { idx, artist in
                    NavigationLink(value: ArtistDestination(id: artist.name, name: artist.name, source: .soundcloud)) {
                        HStack(spacing: 12) {
                            Text("\(idx + 1)")
                                .font(Theme.Typography.caption.monospacedDigit())
                                .foregroundStyle(Theme.Palette.textSecondary)
                                .frame(width: 16, alignment: .trailing)

                            ZStack {
                                Theme.Palette.muted
                                if let url = resolveMediaURL(artist.coverUrl) {
                                    AsyncImage(url: url) { phase in
                                        if let image = phase.image {
                                            image.resizable().scaledToFill()
                                        } else {
                                            artistPlaceholder
                                        }
                                    }
                                } else {
                                    artistPlaceholder
                                }
                            }
                            .frame(width: 40, height: 40)
                            .clipShape(Circle())

                            VStack(alignment: .leading, spacing: 2) {
                                Text(artist.name)
                                    .font(Theme.Typography.body)
                                    .foregroundStyle(Theme.Palette.textPrimary)
                                    .lineLimit(1)
                                Text("\(artist.count) \(pluralRu(artist.count, "прослушивание", "прослушивания", "прослушиваний"))")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.Palette.textSecondary)
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.Layout.screenInset)
        }
    }

    private var artistPlaceholder: some View {
        Image(systemName: "person.fill")
            .font(.system(size: 15))
            .foregroundStyle(Theme.Palette.textTertiary)
    }

    // MARK: - Comments

    private func commentsSection(_ stats: ProfileStats) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading("Комментарии")

            CommentsView(
                kind: .profile,
                targetId: stats.id,
                profileOwnerId: stats.id,
                variant: .card
            )
            .prismCard()
            .padding(.horizontal, Theme.Layout.screenInset)
        }
    }

    // MARK: - Account actions

    private var accountActionsSection: some View {
        SettingsSection(title: "Аккаунт") {
            SettingsButtonRow(
                title: "Синхронизировать медиатеку",
                systemImage: "arrow.triangle.2.circlepath",
                busy: isSyncing
            ) {
                guard !isSyncing else { return }
                isSyncing = true
                Task {
                    await app.library.syncWithServer()
                    isSyncing = false
                    NoticeCenter.shared.show("Синхронизация завершена")
                }
            }
            SettingsDivider()
            SettingsButtonRow(
                title: "Выйти из аккаунта",
                systemImage: "rectangle.portrait.and.arrow.right",
                destructive: true
            ) {
                withAnimation {
                    app.settings.logout()
                }
            }
        }
        .padding(.horizontal, Theme.Layout.screenInset)
    }

    // MARK: - Helpers

    /// "декабря 2025" (genitive month, as in "С нами с декабря 2025"), or nil when the date can't be read.
    private func formattedDate(_ dateStr: String) -> String? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var parsed = formatter.date(from: dateStr)
        if parsed == nil {
            formatter.formatOptions = [.withInternetDateTime]
            parsed = formatter.date(from: dateStr)
        }
        guard let date = parsed else { return nil }
        let outFormatter = DateFormatter()
        outFormatter.locale = Locale(identifier: "ru_RU")
        outFormatter.dateFormat = "MMMM yyyy"
        return outFormatter.string(from: date)
    }
}

// MARK: - Profile Editor sheet

struct EditProfileSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    let stats: ProfileStats?
    
    @State private var bioDraft: String = ""
    @State private var avatarUrlDraft: String = ""
    @State private var bannerUrlDraft: String = ""
    
    @State private var isPinSearchPresented = false
    @State private var selectedPinnedTrack: Track?
    @State private var shouldRemovePinnedTrack = false
    @State private var isSaving = false
    
    // PhotosPicker Items
    @State private var avatarItem: PhotosPickerItem? = nil
    @State private var bannerItem: PhotosPickerItem? = nil
    
    // Drag and Drop hover states
    @State private var isAvatarHovered = false
    @State private var isBannerHovered = false

    init(stats: ProfileStats?) {
        self.stats = stats
        _bioDraft = State(initialValue: stats?.bio ?? "")
        _avatarUrlDraft = State(initialValue: stats?.avatarUrl ?? "")
        _bannerUrlDraft = State(initialValue: stats?.bannerUrl ?? "")
        _selectedPinnedTrack = State(initialValue: stats?.pinnedTrack)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.Palette.background
                    .ignoresSafeArea()
                
                Form {
                    Section("О себе") {
                        TextField("Пару слов о себе", text: $bioDraft)
                            .foregroundStyle(.white)
                            .onChange(of: bioDraft) { _, newValue in
                                if newValue.count > 120 {
                                    bioDraft = String(newValue.prefix(120))
                                }
                            }
                        
                        Text("\(bioDraft.count) из 120")
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(Theme.Palette.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    
                    Section("Аватар") {
                        avatarUploadView
                        
                        TextField("Ссылка на изображение", text: $avatarUrlDraft)
                            .textInputAutocapitalization(.none)
                            .autocorrectionDisabled()
                            .foregroundStyle(.white)
                            .font(.system(size: 13))
                    }
                    
                    Section("Обложка") {
                        bannerUploadView
                        
                        TextField("Ссылка на изображение", text: $bannerUrlDraft)
                            .textInputAutocapitalization(.none)
                            .autocorrectionDisabled()
                            .foregroundStyle(.white)
                            .font(.system(size: 13))
                    }
                    
                    Section("Любимый трек") {
                        if shouldRemovePinnedTrack {
                            Text("Любимый трек будет убран после сохранения")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.Palette.destructive)
                        } else if let track = selectedPinnedTrack {
                            HStack(spacing: 12) {
                                AsyncImage(url: track.artworkURL) { phase in
                                    if let image = phase.image {
                                        image.resizable().scaledToFill()
                                    } else {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color.white.opacity(0.04))
                                    }
                                }
                                .frame(width: 46, height: 46)
                                .clipShape(RoundedRectangle(cornerRadius: Theme.Layout.cornerSmall))
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(track.title)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(Theme.Palette.textPrimary)
                                        .lineLimit(1)
                                    Text(track.artist)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Theme.Palette.textSecondary)
                                        .lineLimit(1)
                                }
                                
                                Spacer()
                            }
                            .padding(.vertical, 4)
                        } else {
                            Text("Не выбрано")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.Palette.textSecondary)
                        }
                        
                        HStack(spacing: 12) {
                            Button("Выбрать трек") {
                                isPinSearchPresented = true
                            }
                            .buttonStyle(.bordered)
                            .tint(.white)
                            .foregroundStyle(.white)
                            
                            if selectedPinnedTrack != nil && !shouldRemovePinnedTrack {
                                Button("Убрать", role: .destructive) {
                                    shouldRemovePinnedTrack = true
                                }
                                .buttonStyle(.bordered)
                                .tint(.red)
                            } else if shouldRemovePinnedTrack {
                                Button("Вернуть") {
                                    shouldRemovePinnedTrack = false
                                }
                                .buttonStyle(.bordered)
                                .tint(.gray)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Color.clear)
            }
            .navigationTitle("Настройки профиля")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.white)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSaving ? "Сохраняем…" : "Готово") {
                        saveProfile()
                    }
                    .disabled(isSaving)
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $isPinSearchPresented) {
                PinnedTrackSearchSheet { track in
                    selectedPinnedTrack = track
                    shouldRemovePinnedTrack = false
                }
            }
            .onChange(of: avatarItem) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self) {
                        let base64 = data.base64EncodedString()
                        avatarUrlDraft = "data:image/jpeg;base64,\(base64)"
                    }
                }
            }
            .onChange(of: bannerItem) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self) {
                        let base64 = data.base64EncodedString()
                        bannerUrlDraft = "data:image/jpeg;base64,\(base64)"
                    }
                }
            }
        }
    }
    
    // Custom drop-zone and picker for Avatar
    private var avatarUploadView: some View {
        VStack(spacing: 12) {
            ZStack {
                previewImage(urlStr: avatarUrlDraft)
                    .frame(width: 96, height: 96)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Theme.Palette.border, lineWidth: 0.5))
                
                if isAvatarHovered {
                    Circle()
                        .fill(Color.black.opacity(0.5))
                        .overlay(
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(.white)
                        )
                }
            }
            .frame(width: 96, height: 96)
            .onDrop(of: [.image, .fileURL], isTargeted: $isAvatarHovered) { providers in
                handleDroppedImage(providers: providers, isAvatar: true)
            }
            
            PhotosPicker(selection: $avatarItem, matching: .images) {
                Label("Выбрать фото", systemImage: "photo.on.rectangle")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.1), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
    
    // Custom drop-zone and picker for Banner
    private var bannerUploadView: some View {
        VStack(spacing: 12) {
            ZStack {
                previewImage(urlStr: bannerUrlDraft)
                    .frame(width: 240, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium).strokeBorder(Theme.Palette.border, lineWidth: 0.5))
                
                if isBannerHovered {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.black.opacity(0.5))
                        .overlay(
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(.white)
                        )
                }
            }
            .frame(width: 240, height: 120)
            .onDrop(of: [.image, .fileURL], isTargeted: $isBannerHovered) { providers in
                handleDroppedImage(providers: providers, isAvatar: false)
            }
            
            PhotosPicker(selection: $bannerItem, matching: .images) {
                Label("Выбрать обложку", systemImage: "photo.on.rectangle")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.1), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
    
    @ViewBuilder
    private func previewImage(urlStr: String) -> some View {
        if urlStr.hasPrefix("data:image"),
           let data = base64ToData(urlStr),
           let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        } else if let url = URL(string: urlStr) {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    Color.white.opacity(0.04)
                }
            }
        } else {
            Color.white.opacity(0.04)
        }
    }
    
    private func base64ToData(_ base64Str: String) -> Data? {
        let parts = base64Str.components(separatedBy: ";base64,")
        guard parts.count == 2 else { return nil }
        return Data(base64Encoded: parts[1])
    }
    
    private func handleDroppedImage(providers: [NSItemProvider], isAvatar: Bool) -> Bool {
        guard let provider = providers.first else { return false }
        
        if provider.canLoadObject(ofClass: UIImage.self) {
            provider.loadObject(ofClass: UIImage.self) { image, error in
                if let uiImage = image as? UIImage,
                   let data = uiImage.jpegData(compressionQuality: 0.8) {
                    let base64 = data.base64EncodedString()
                    let dataUri = "data:image/jpeg;base64,\(base64)"
                    Task { @MainActor in
                        if isAvatar {
                            avatarUrlDraft = dataUri
                        } else {
                            bannerUrlDraft = dataUri
                        }
                    }
                }
            }
            return true
        }
        return false
    }

    private func saveProfile() {
        isSaving = true
        
        Task {
            let success = await app.profile.updateProfile(
                client: app.api,
                userId: app.settings.userId,
                avatarUrl: avatarUrlDraft.trimmingCharacters(in: .whitespacesAndNewlines),
                bannerUrl: bannerUrlDraft.trimmingCharacters(in: .whitespacesAndNewlines),
                bio: bioDraft.trimmingCharacters(in: .whitespacesAndNewlines),
                pinnedTrack: shouldRemovePinnedTrack ? nil : selectedPinnedTrack,
                shouldRemovePinnedTrack: shouldRemovePinnedTrack
            )
            isSaving = false
            if success {
                dismiss()
            }
        }
    }
}

// MARK: - Track search for pin

struct PinnedTrackSearchSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    
    let onSelect: (Track) -> Void
    
    @State private var query = ""
    @State private var tracks: [Track] = []
    @State private var isSearching = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.Palette.background
                    .ignoresSafeArea()
                
                VStack(spacing: 12) {
                    // Custom search field
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Theme.Palette.textTertiary)
                        TextField("Трек или исполнитель", text: $query)
                            .foregroundStyle(.white)
                            .tint(.white)
                            .onSubmit {
                                performSearch()
                            }
                    }
                    .padding(10)
                    .background(Theme.Palette.surface, in: RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium))
                    .padding(.horizontal, Theme.Layout.screenInset)
                    .padding(.top, 12)
                    
                    if isSearching {
                        Spacer()
                        ProgressView()
                            .tint(.white)
                        Spacer()
                    } else if tracks.isEmpty {
                        Spacer()
                        Text(query.isEmpty ? "Найдите трек по названию или исполнителю" : "Ничего не найдено")
                            .foregroundStyle(Theme.Palette.textSecondary)
                        Spacer()
                    } else {
                        List(tracks) { track in
                            Button {
                                onSelect(track)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    AsyncImage(url: track.artworkURL) { phase in
                                        if let image = phase.image {
                                            image.resizable().scaledToFill()
                                        } else {
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(Color.white.opacity(0.04))
                                        }
                                    }
                                    .frame(width: 40, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(track.title)
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        Text(track.artist)
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.Palette.textSecondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: "plus.circle")
                                        .foregroundStyle(Theme.Palette.textSecondary)
                                }
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Color.clear)
                        }
                        .scrollContentBackground(.hidden)
                        .listStyle(.plain)
                    }
                }
            }
            .navigationTitle("Выбор трека")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                        .foregroundStyle(.white)
                }
            }
        }
    }
    
    private func performSearch() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSearching = true
        Task {
            do {
                let response = try await app.api.search(query: trimmed)
                self.tracks = response.tracks
            } catch {
                print("[PinSearch] error: \(error)")
            }
            isSearching = false
        }
    }
}

// MARK: - Badge Details Definition

struct BadgeDetails: Identifiable {
    let id: String
    let label: String
    let description: String
    let iconName: String
    let color: Color
    let bgColors: [Color]
}

let badgeCatalog: [BadgeDetails] = [
    // Labels and descriptions match the web catalog (lib/badges.ts); the server
    // unlocks them in /api/user/profile/stats with these thresholds.
    BadgeDetails(id: "melomaniac", label: "Меломан", description: "Прослушать 50 треков", iconName: "music.note", color: .yellow, bgColors: [Color.yellow.opacity(0.12), Color.yellow.opacity(0.04)]),
    BadgeDetails(id: "marathoner", label: "Марафонец", description: "Прослушать 500 треков", iconName: "bolt.fill", color: .orange, bgColors: [Color.orange.opacity(0.12), Color.orange.opacity(0.04)]),
    BadgeDetails(id: "loyal_fan", label: "Преданный фанат", description: "Добавить 10 треков в любимое", iconName: "heart.fill", color: .pink, bgColors: [Color.pink.opacity(0.12), Color.pink.opacity(0.04)]),
    BadgeDetails(id: "collector", label: "Коллекционер", description: "Добавить 100 треков в любимое", iconName: "star.fill", color: .yellow, bgColors: [Color.yellow.opacity(0.12), Color.yellow.opacity(0.04)]),
    BadgeDetails(id: "curator", label: "Куратор", description: "Создать 3 плейлиста", iconName: "music.note.list", color: .cyan, bgColors: [Color.cyan.opacity(0.12), Color.cyan.opacity(0.04)]),
    BadgeDetails(id: "architect", label: "Архитектор звука", description: "Создать 10 плейлистов", iconName: "square.stack.3d.down.right.fill", color: .blue, bgColors: [Color.blue.opacity(0.12), Color.blue.opacity(0.04)]),
    BadgeDetails(id: "designer", label: "Дизайнер", description: "Создать тему оформления", iconName: "paintpalette.fill", color: .emerald, bgColors: [Color.emerald.opacity(0.12), Color.emerald.opacity(0.04)]),
    BadgeDetails(id: "pioneer", label: "Первопроходец", description: "Быть с нами больше недели", iconName: "flag.fill", color: .purple, bgColors: [Color.purple.opacity(0.12), Color.purple.opacity(0.04)]),
    BadgeDetails(id: "veteran", label: "Старожил", description: "Быть с нами больше 90 дней", iconName: "medal.fill", color: .indigo, bgColors: [Color.indigo.opacity(0.12), Color.indigo.opacity(0.04)]),
    BadgeDetails(id: "night_owl", label: "Ночная сова", description: "Слушать музыку глубокой ночью", iconName: "moon.stars.fill", color: .purple, bgColors: [Color.purple.opacity(0.12), Color.purple.opacity(0.04)]),
    BadgeDetails(id: "commentator", label: "Комментатор", description: "Оставить 5 комментариев", iconName: "bubble.left.and.bubble.right.fill", color: .teal, bgColors: [Color.teal.opacity(0.12), Color.teal.opacity(0.04)]),
    BadgeDetails(id: "prism_plus", label: "Prism Plus", description: "Выдаётся владельцам подписки Prism Plus", iconName: "crown.fill", color: .yellow, bgColors: [Color.yellow.opacity(0.15), Color.purple.opacity(0.1)])
]
