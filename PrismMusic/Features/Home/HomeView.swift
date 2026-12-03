//
//  HomeView.swift
//  PrismMusic
//
//  Home feed, laid out like the web home page: blurred cover behind the
//  header, pill tabs, and 2-column grids of playlist cards.
//   - "Подборки" / "Ещё": SoundCloud playlists from /api/music/recommendations
//     (first 12 / the rest)
//   - "Миксы": the account's daily mixes from /api/music/mix
//

import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var app
    @State private var activeTab: HomeTab = .home

    enum HomeTab {
        case home, hot, mix
    }

    private let tabs: [SegmentedTab<HomeTab>] = [
        SegmentedTab<HomeTab>(id: .home, label: "Подборки"),
        SegmentedTab<HomeTab>(id: .hot, label: "Ещё"),
        SegmentedTab<HomeTab>(id: .mix, label: "Миксы")
    ]

    private let gridColumns: [GridItem] = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                ImmersiveBackground()
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ViewHeader(title: "Главная")

                        if app.networkMonitor.isConnected {
                            WaveCard()
                                .padding(.bottom, 20)
                        }

                        if !app.networkMonitor.isConnected {
                            offlinePlaceholder
                        } else {
                            switch app.recommendations.state {
                            case .idle, .loading:
                                LoadingStateView(label: "Загружаем подборки…")
                            case .failed(let message):
                                errorState(title: "Не удалось загрузить подборки", message: message) {
                                    Task { await app.recommendations.refresh(client: app.api) }
                                }
                            case .loaded:
                                VStack(alignment: .leading, spacing: 0) {
                                    SegmentedTabs(tabs: tabs, selection: $activeTab)
                                        .padding(.bottom, 20)

                                    if activeTab == .mix {
                                        dailyMixesSection
                                    } else {
                                        albumGrid
                                        if activeTab == .home {
                                            recentlyPlayedSection
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .background(alignment: .top) {
                        CoverBackdrop(url: backdropURL, height: 340)
                            .offset(y: -100)
                    }
                    .padding(.bottom, Theme.Layout.bottomClearance)
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    if activeTab == .mix {
                        if app.settings.isLoggedIn {
                            await app.recommendations.refreshDailyMixes(client: app.api, userId: app.settings.userId)
                        }
                    } else {
                        await app.recommendations.refresh(client: app.api)
                    }
                }
            }
            .navigationBarHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Album.self) { album in
                PlaylistDetailView(album: album)
            }
            .navigationDestination(for: ArtistDestination.self) { dest in
                ArtistView(destination: dest)
            }
        }
    }

    /// Cover of the playing track, else of the first playlist.
    private var backdropURL: URL? {
        app.audio.currentTrack?.artworkURL ?? app.recommendations.albums.first?.artworkURL
    }

    // MARK: - States

    private func errorState(title: String, message: String, retry: @escaping () -> Void) -> some View {
        EmptyStateView(systemImage: "exclamationmark.triangle", title: title, message: message) {
            PlayAllButton(label: "Повторить", systemImage: "arrow.clockwise", action: retry)
        }
    }

    private var offlinePlaceholder: some View {
        EmptyStateView(
            systemImage: "wifi.slash",
            title: "Нет подключения к интернету",
            message: "Скачанные треки можно слушать в Медиатеке."
        )
    }

    // MARK: - Playlist grids

    private var displayedAlbums: [Album] {
        let albums = app.recommendations.albums
        guard !albums.isEmpty else { return [] }
        if activeTab == .home {
            return Array(albums.prefix(12))
        } else {
            if albums.count > 12 {
                return Array(albums.suffix(from: 12))
            } else {
                let halfIndex = albums.count / 2
                return Array(albums.suffix(from: halfIndex))
            }
        }
    }

    private var albumGrid: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading(activeTab == .home ? "Плейлисты SoundCloud" : "Ещё плейлисты")

            if displayedAlbums.isEmpty {
                EmptyStateView(
                    systemImage: "square.stack",
                    title: "Подборок нет",
                    message: "Потяните экран вниз, чтобы обновить."
                )
            } else {
                LazyVGrid(columns: gridColumns, spacing: 20) {
                    ForEach(displayedAlbums) { album in
                        AlbumCardView(album: album)
                    }
                }
                .padding(.horizontal, Theme.Layout.screenInset)
            }
        }
    }

    /// First six playlists of the "Ещё" tab, with a shortcut to it.
    private var recentlyPlayedSection: some View {
        Group {
            let albums = app.recommendations.albums
            let limit = activeTab == .home ? 12 : 6
            if albums.count > limit {
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeading(title: "Ещё плейлисты") {
                        Button {
                            withAnimation(Theme.Motion.standard) { activeTab = .hot }
                        } label: {
                            Text("Все")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Theme.Palette.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }

                    LazyVGrid(columns: gridColumns, spacing: 20) {
                        ForEach(Array(albums.suffix(from: limit).prefix(6))) { album in
                            AlbumCardView(album: album)
                        }
                    }
                    .padding(.horizontal, Theme.Layout.screenInset)
                }
                .padding(.top, Theme.Layout.sectionSpacing)
            }
        }
    }

    // MARK: - Daily mixes

    @ViewBuilder
    private var dailyMixesSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !app.settings.isLoggedIn {
                EmptyStateView(
                    systemImage: "person.crop.circle",
                    title: "Войдите в аккаунт",
                    message: "Миксы собираются из лайков и истории прослушивания аккаунта."
                )
            } else {
                SectionHeading("Дневные миксы")

                Text("Из ваших лайков и истории прослушивания, обновляются раз в день.")
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .padding(.horizontal, Theme.Layout.screenInset)
                    .padding(.bottom, 16)

                switch app.recommendations.dailyMixesState {
                case .idle, .loading:
                    LoadingStateView()
                case .failed(let msg):
                    errorState(title: "Не удалось загрузить миксы", message: msg) {
                        Task {
                            await app.recommendations.refreshDailyMixes(client: app.api, userId: app.settings.userId)
                        }
                    }
                case .loaded:
                    if app.recommendations.dailyMixes.isEmpty {
                        EmptyStateView(
                            systemImage: "square.stack",
                            title: "Миксов нет",
                            message: "Потяните экран вниз, чтобы обновить."
                        )
                    } else {
                        LazyVGrid(columns: gridColumns, spacing: 20) {
                            ForEach(app.recommendations.dailyMixes) { album in
                                AlbumCardView(album: album)
                            }
                        }
                        .padding(.horizontal, Theme.Layout.screenInset)
                    }
                }
            }
        }
        .task(id: activeTab) {
            if activeTab == .mix, app.settings.isLoggedIn {
                await app.recommendations.loadDailyMixesIfNeeded(client: app.api, userId: app.settings.userId)
            }
        }
    }
}

// MARK: - Album card (matches web album-card.tsx)

struct AlbumCardView: View {
    let album: Album

    var body: some View {
        NavigationLink(value: album) {
            VStack(alignment: .leading, spacing: 8) {
                // Square cover
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { coverImage }
                    .background(Theme.Palette.muted)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                            .strokeBorder(Theme.Palette.border, lineWidth: 0.5)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(album.title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .lineLimit(1)
                        .multilineTextAlignment(.leading)
                    Text(album.artist)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .lineLimit(1)
                        .multilineTextAlignment(.leading)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }

    @ViewBuilder
    private var coverImage: some View {
        CachedAsyncImage(url: album.artworkURL) { phase in
            if let image = phase.image {
                image.resizable()
                    .scaledToFill()
            } else if phase.error != nil {
                fallbackCover
            } else {
                Theme.Palette.muted
            }
        }
    }

    private var fallbackCover: some View {
        ZStack {
            Theme.Palette.muted
            Image(systemName: "music.note")
                .font(.system(size: 28, weight: .regular))
                .foregroundStyle(Theme.Palette.textTertiary)
        }
    }
}
