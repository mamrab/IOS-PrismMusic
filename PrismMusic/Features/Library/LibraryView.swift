//
//  LibraryView.swift
//  PrismMusic
//
//  Liked tracks, playlists, followed artists and listening history, switched
//  with pill tabs under the page header.
//
import SwiftUI

struct LibraryView: View {
    @Environment(AppState.self) private var app

    enum LibraryTab: String, CaseIterable, Identifiable {
        case favorites = "Любимое"
        case playlists = "Плейлисты"
        case artists = "Исполнители"
        case history = "История"
        var id: String { self.rawValue }
    }

    @State private var activeTab: LibraryTab = .favorites
    @State private var isShowingCreateDialog = false
    @State private var newPlaylistName = ""
    @State private var newPlaylistDescription = ""
    @State private var artistDestination: ArtistDestination?
    @State private var followedArtists: [FollowedArtistDTO] = []
    @State private var isLoadingArtists = false

    private var tracksToDisplay: [Track] {
        if !app.networkMonitor.isConnected {
            return app.library.likedTracks.filter { app.downloadStore.isDownloaded($0.id) }
        } else {
            return app.library.likedTracks
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ImmersiveBackground()
                    .ignoresSafeArea()

                if activeTab == .playlists {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            headerSection
                            pickerSection
                                .padding(.bottom, 20)
                            playlistsSection
                        }
                        .padding(.bottom, Theme.Layout.bottomClearance)
                    }
                    .scrollIndicators(.hidden)
                    .refreshable {
                        await app.library.syncWithServer()
                    }
                } else {
                    List {
                        Section {
                            if activeTab == .favorites {
                                favoritesListRows
                            } else if activeTab == .artists {
                                artistsListRows
                            } else {
                                historyListRows
                            }
                        } header: {
                            VStack(alignment: .leading, spacing: 0) {
                                headerSection
                                pickerSection
                            }
                            .padding(.bottom, 12)
                            .listRowInsets(EdgeInsets())
                            .textCase(nil)
                        }

                        Color.clear
                            .frame(height: Theme.Layout.bottomClearance)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
                    .scrollIndicators(.hidden)
                    .refreshable {
                        if activeTab == .history {
                            if app.settings.isLoggedIn {
                                await app.recent.fetchHistory(client: app.api, userId: app.settings.userId)
                            }
                        } else if activeTab == .artists {
                            await fetchFollowedArtists()
                        } else {
                            await app.library.syncWithServer()
                        }
                    }
                }
            }
            .onChange(of: activeTab) { _, newValue in
                if newValue == .history && app.settings.isLoggedIn {
                    Task {
                        await app.recent.fetchHistory(client: app.api, userId: app.settings.userId)
                    }
                } else if newValue == .artists {
                    Task {
                        await fetchFollowedArtists()
                    }
                }
            }
            .navigationBarHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $artistDestination) { dest in
                ArtistView(destination: dest)
            }
            .alert("Новый плейлист", isPresented: $isShowingCreateDialog) {
                TextField("Название", text: $newPlaylistName)
                TextField("Описание (необязательно)", text: $newPlaylistDescription)
                Button("Создать") {
                    let name = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let desc = newPlaylistDescription.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !name.isEmpty {
                        Task {
                            let created = await app.library.createPlaylist(name: name, description: desc)
                            if created == nil {
                                NoticeCenter.shared.show("Не удалось создать плейлист", isError: true)
                            }
                        }
                    }
                    newPlaylistName = ""
                    newPlaylistDescription = ""
                }
                Button("Отмена", role: .cancel) {
                    newPlaylistName = ""
                    newPlaylistDescription = ""
                }
            }
        }
    }

    // MARK: - Header

    private var headerMeta: String? {
        switch activeTab {
        case .favorites:
            let count = tracksToDisplay.count
            if !app.networkMonitor.isConnected {
                return "Скачано \(count) \(pluralRu(count, "трек", "трека", "треков")), офлайн"
            }
            return "\(count) \(pluralRu(count, "трек", "трека", "треков"))"
        case .playlists:
            guard app.settings.isLoggedIn else { return nil }
            let count = app.library.playlists.count
            return "\(count) \(pluralRu(count, "плейлист", "плейлиста", "плейлистов"))"
        case .artists:
            guard app.settings.isLoggedIn, !followedArtists.isEmpty else { return nil }
            let count = followedArtists.count
            return "\(count) \(pluralRu(count, "исполнитель", "исполнителя", "исполнителей"))"
        case .history:
            guard app.settings.isLoggedIn, !app.recent.tracks.isEmpty else { return nil }
            let count = app.recent.tracks.count
            return "\(count) \(pluralRu(count, "трек", "трека", "треков"))"
        }
    }

    private var headerSection: some View {
        ViewHeader(title: "Медиатека", meta: headerMeta) {
            if activeTab == .playlists && app.settings.isLoggedIn {
                PillIconButton(systemImage: "plus", label: "Создать") {
                    isShowingCreateDialog = true
                }
            }
        }
    }

    private var pickerSection: some View {
        SegmentedTabs(
            tabs: LibraryTab.allCases.map { SegmentedTab(id: $0, label: $0.rawValue) },
            selection: $activeTab
        )
    }

    private func emptyRow<Content: View>(_ content: Content) -> some View {
        content
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    // MARK: - Favorites

    @ViewBuilder
    private var favoritesListRows: some View {
        if tracksToDisplay.isEmpty {
            emptyRow(emptyState)
        } else {
            ForEach(tracksToDisplay) { track in
                TrackRowView(
                    track: track,
                    isPlaying: app.audio.currentTrack?.id == track.id && app.audio.isPlaying,
                    onTap: {
                        if let idx = tracksToDisplay.firstIndex(of: track) {
                            app.audio.play(queue: tracksToDisplay, startAt: idx)
                        }
                    },
                    onLikeToggle: { app.library.toggleLike(track) },
                    liked: true,
                    onArtistTap: {
                        let rawId = track.id.components(separatedBy: ":").last ?? track.id
                        artistDestination = ArtistDestination(
                            id: rawId,
                            name: track.artist,
                            source: track.source ?? .soundcloud
                        )
                    }
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        app.library.toggleLike(track)
                        HapticFeedback.notification(.success)
                    } label: {
                        Label("Убрать из любимого", systemImage: "heart.slash")
                    }
                }
            }
        }
    }

    // MARK: - Playlists

    private var playlistsSection: some View {
        Group {
            if !app.settings.isLoggedIn {
                guestPlaylistsView
            } else if app.library.playlists.isEmpty {
                emptyPlaylistsState
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                    alignment: .leading,
                    spacing: 20
                ) {
                    ForEach(app.library.playlists) { playlist in
                        NavigationLink {
                            PlaylistDetailView(album: playlist)
                        } label: {
                            PlaylistGridCard(playlist: playlist)
                        }
                        .buttonStyle(PressableStyle())
                        .contextMenu {
                            Button(role: .destructive) {
                                Task {
                                    await app.library.deletePlaylist(playlist)
                                }
                            } label: {
                                Label("Удалить плейлист", systemImage: "trash")
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.Layout.screenInset)
            }
        }
    }

    // MARK: - History

    @ViewBuilder
    private var historyListRows: some View {
        if !app.settings.isLoggedIn {
            emptyRow(guestHistoryView)
        } else if app.recent.isLoading && app.recent.tracks.isEmpty {
            emptyRow(LoadingStateView())
        } else if app.recent.tracks.isEmpty {
            emptyRow(emptyHistoryState)
        } else {
            ForEach(app.recent.tracks) { track in
                let isLiked = app.library.isLiked(track)
                TrackRowView(
                    track: track,
                    isPlaying: app.audio.currentTrack?.id == track.id && app.audio.isPlaying,
                    onTap: {
                        app.audio.play(queue: app.recent.tracks, startAt: app.recent.tracks.firstIndex(where: { $0.id == track.id }) ?? 0)
                    },
                    onLikeToggle: { app.library.toggleLike(track) },
                    liked: isLiked,
                    onArtistTap: {
                        let rawId = track.id.components(separatedBy: ":").last ?? track.id
                        artistDestination = ArtistDestination(
                            id: rawId,
                            name: track.artist,
                            source: track.source ?? .soundcloud
                        )
                    }
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                    Button {
                        app.library.toggleLike(track)
                        HapticFeedback.notification(.success)
                    } label: {
                        Label(isLiked ? "Убрать из любимого" : "В любимое", systemImage: isLiked ? "heart.slash" : "heart")
                    }
                    .tint(isLiked ? Color.gray : Theme.Palette.liked)
                }
            }
        }
    }

    // MARK: - Empty states

    private var guestHistoryView: some View {
        EmptyStateView(
            systemImage: "person.crop.circle",
            title: "Вход не выполнен",
            message: "Войдите в аккаунт, чтобы видеть историю прослушиваний."
        )
    }

    private var emptyHistoryState: some View {
        EmptyStateView(
            systemImage: "clock",
            title: "История пуста",
            message: "Здесь будут треки, которые вы слушали."
        )
    }

    private var emptyState: some View {
        EmptyStateView(
            systemImage: app.networkMonitor.isConnected ? "heart" : "wifi.slash",
            title: app.networkMonitor.isConnected ? "Нет любимых треков" : "Нет скачанных треков",
            message: app.networkMonitor.isConnected
                ? "Нажмите на сердце у трека, чтобы добавить его сюда."
                : "Скачайте треки в настройках, чтобы слушать их офлайн."
        )
    }

    private var guestPlaylistsView: some View {
        EmptyStateView(
            systemImage: "person.crop.circle",
            title: "Вход не выполнен",
            message: "Войдите в аккаунт, чтобы создавать плейлисты."
        )
    }

    private var emptyPlaylistsState: some View {
        EmptyStateView(
            systemImage: "music.note.list",
            title: "Плейлистов пока нет",
            message: "Создайте первый плейлист."
        ) {
            PlayAllButton(label: "Создать плейлист", systemImage: "plus") {
                isShowingCreateDialog = true
            }
        }
    }

    private var guestArtistsView: some View {
        EmptyStateView(
            systemImage: "person.crop.circle",
            title: "Вход не выполнен",
            message: "Войдите в аккаунт, чтобы подписываться на исполнителей."
        )
    }

    private var emptyArtistsState: some View {
        EmptyStateView(
            systemImage: "person.2",
            title: "Нет исполнителей",
            message: "Подпишитесь на исполнителя на его странице."
        )
    }

    // MARK: - Artists

    @ViewBuilder
    private var artistsListRows: some View {
        if !app.settings.isLoggedIn {
            emptyRow(guestArtistsView)
        } else if isLoadingArtists && followedArtists.isEmpty {
            emptyRow(LoadingStateView())
        } else if followedArtists.isEmpty {
            emptyRow(emptyArtistsState)
        } else {
            ForEach(followedArtists) { artist in
                Button {
                    artistDestination = ArtistDestination(
                        id: artist.id,
                        name: artist.name,
                        source: artist.source
                    )
                } label: {
                    HStack(spacing: 12) {
                        CachedAsyncImage(url: MediaURL.resolve(string: artist.avatarUrl)) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFill()
                            } else {
                                Circle().fill(Theme.Palette.muted)
                                    .overlay {
                                        Image(systemName: "person.fill")
                                            .font(.system(size: 18))
                                            .foregroundStyle(Theme.Palette.textTertiary)
                                    }
                            }
                        }
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 2) {
                            Text(artist.name)
                                .font(Theme.Typography.body)
                                .foregroundStyle(Theme.Palette.textPrimary)
                                .lineLimit(1)

                            HStack(spacing: 5) {
                                if artist.source.hasCustomIcon {
                                    Image(artist.source.rawValue)
                                        .resizable()
                                        .renderingMode(.template)
                                        .scaledToFit()
                                        .frame(width: 10, height: 10)
                                }
                                Text(artist.source.label)
                                    .font(.system(size: 13))
                            }
                            .foregroundStyle(Theme.Palette.textSecondary)
                        }

                        Spacer(minLength: 8)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.Palette.textTertiary)
                    }
                    .padding(.horizontal, Theme.Layout.screenInset)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
    }

    private func fetchFollowedArtists() async {
        guard app.settings.isLoggedIn else { return }
        isLoadingArtists = true
        do {
            let fetched = try await app.api.followedArtists(userId: app.settings.userId)
            self.followedArtists = fetched
        } catch {
            print("[LibraryView] Failed to fetch followed artists: \(error)")
        }
        isLoadingArtists = false
    }
}

struct PlaylistGridCard: View {
    let playlist: Album

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Theme.Palette.muted
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    CachedAsyncImage(url: playlist.artworkURL) { phase in
                        if let image = phase.image {
                            image
                                .resizable()
                                .scaledToFill()
                        } else {
                            Image(systemName: "music.note.list")
                                .font(.system(size: 28))
                                .foregroundStyle(Theme.Palette.textTertiary)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(playlist.title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .lineLimit(1)

                if !playlist.artist.isEmpty {
                    Text(playlist.artist) // Displays description
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
