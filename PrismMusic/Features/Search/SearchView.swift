//
//  SearchView.swift
//  PrismMusic
//
//  Debounced search across the backend's sources (SoundCloud, YouTube Music,
//  Spotify, and Yandex Music when a token is set). Results: a horizontal row
//  of playlist cards, then a flat list of tracks.
//

import SwiftUI

struct SearchView: View {
    @Environment(AppState.self) private var app
    @Binding var pendingArtistDestination: ArtistDestination?
    @State private var query: String = ""
    @State private var artistDestination: ArtistDestination?
    @FocusState private var fieldFocused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                ImmersiveBackground()
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 0) {
                    ViewHeader(title: "Поиск")

                    searchField

                    if !app.networkMonitor.isConnected {
                        offlinePlaceholder
                    } else {
                        content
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
            .navigationDestination(item: $artistDestination) { dest in
                ArtistView(destination: dest)
            }
            .onChange(of: pendingArtistDestination) { _, dest in
                if let dest {
                    artistDestination = dest
                    pendingArtistDestination = nil
                }
            }
        }
    }

    // MARK: - Search field

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.Palette.textSecondary)

            TextField("Трек, артист или плейлист", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .focused($fieldFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .foregroundStyle(Theme.Palette.textPrimary)
                .tint(Theme.Palette.textPrimary)
                .onChange(of: query) { _, newValue in
                    app.search.update(query: newValue, client: app.api)
                }

            if !query.isEmpty {
                Button {
                    query = ""
                    app.search.clear()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.Palette.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Очистить")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                .fill(Theme.Palette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                .strokeBorder(fieldFocused ? Color.white.opacity(0.2) : Theme.Palette.border, lineWidth: 0.5)
        )
        .animation(.easeOut(duration: 0.15), value: fieldFocused)
        .padding(.horizontal, Theme.Layout.screenInset)
        .padding(.bottom, 12)
    }

    // MARK: - Content states

    @ViewBuilder
    private var content: some View {
        switch app.search.state {
        case .idle:
            idleState
        case .searching:
            LoadingStateView(label: "Ищем «\(app.search.query)»…")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

        case .results(let tracks, let albums):
            if tracks.isEmpty && albums.isEmpty {
                emptyState
            } else {
                resultsList(tracks: tracks, albums: albums)
            }

        case .failed(let message):
            EmptyStateView(
                systemImage: "exclamationmark.triangle",
                title: "Не удалось выполнить поиск",
                message: message
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private var idleState: some View {
        EmptyStateView(
            systemImage: "magnifyingglass",
            title: "Введите запрос",
            message: "Ищем в SoundCloud, YouTube Music и Spotify, а с токеном из настроек — и в Яндекс Музыке."
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var emptyState: some View {
        EmptyStateView(
            systemImage: "magnifyingglass",
            title: "Ничего не найдено",
            message: "По запросу «\(app.search.query)» ничего нет. Попробуйте написать иначе."
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func resultsList(tracks: [Track], albums: [Album]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Layout.sectionSpacing) {
                if !albums.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        SectionHeading("Плейлисты")

                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 12) {
                                ForEach(albums) { album in
                                    searchPlaylistCard(album)
                                }
                            }
                            .padding(.horizontal, Theme.Layout.screenInset)
                        }
                    }
                }

                if !tracks.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        SectionHeading("Треки")

                        LazyVStack(spacing: 0) {
                            ForEach(tracks) { track in
                                TrackRowView(
                                    track: track,
                                    isPlaying: app.audio.currentTrack?.id == track.id && app.audio.isPlaying,
                                    onTap: {
                                        if let idx = tracks.firstIndex(of: track) {
                                            app.audio.play(queue: tracks, startAt: idx)
                                        }
                                    },
                                    onLikeToggle: { app.library.toggleLike(track) },
                                    liked: app.library.isLiked(track),
                                    onArtistTap: {
                                        // Navigate to artist — use track's raw ID (strip source prefix)
                                        let rawId = track.id.components(separatedBy: ":").last ?? track.id
                                        artistDestination = ArtistDestination(
                                            id: rawId,
                                            name: track.artist,
                                            source: track.source ?? .soundcloud
                                        )
                                    }
                                )
                            }
                        }
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, Theme.Layout.bottomClearance)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
    }

    private func searchPlaylistCard(_ album: Album) -> some View {
        NavigationLink(value: album) {
            VStack(alignment: .leading, spacing: 6) {
                CoverThumb(url: album.artworkURL, size: 120, cornerRadius: Theme.Layout.cornerMedium)

                VStack(alignment: .leading, spacing: 2) {
                    Text(album.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .lineLimit(1)
                    Text(album.artist)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .lineLimit(1)
                }
                .frame(width: 120, alignment: .leading)
            }
        }
        .buttonStyle(PressableStyle())
    }

    private var offlinePlaceholder: some View {
        EmptyStateView(
            systemImage: "wifi.slash",
            title: "Нет подключения к интернету",
            message: "Поиск работает только онлайн. Скачанные треки есть в Медиатеке."
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
