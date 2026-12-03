//
//  PlaylistDetailView.swift
//  PrismMusic
//
//  Detailed view for playlists and albums.
//  Fetches tracklist dynamically from the backend client on load.
//

import SwiftUI

struct PlaylistDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    let album: Album

    @State private var tracks: [Track] = []
    @State private var isLoading = false
    @State private var errorMessage: String? = nil

    @State private var playlistTitle: String = ""
    @State private var playlistDescription: String = ""
    @State private var playlistCoverURL: URL? = nil
    @State private var isShowingEditSheet = false
    @State private var artistDestination: ArtistDestination?

    init(album: Album) {
        self.album = album
        _playlistTitle = State(initialValue: album.title)
        _playlistDescription = State(initialValue: album.artist)
        _playlistCoverURL = State(initialValue: album.artworkURL)
    }

    private var trackCountText: String? {
        guard !tracks.isEmpty else { return nil }
        return "\(tracks.count) \(pluralRu(tracks.count, "трек", "трека", "треков"))"
    }

    var body: some View {
        ZStack(alignment: .top) {
            Theme.Palette.background
                .ignoresSafeArea()

            CoverBackdrop(url: playlistCoverURL, height: 380)
                .ignoresSafeArea(edges: .top)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.top, 70) // room for the back button

                    controlsSection
                        .padding(.top, 20)

                    Group {
                        if isLoading {
                            LoadingStateView()
                        } else if let errorMessage {
                            errorView(errorMessage)
                        } else if tracks.isEmpty {
                            emptyState
                        } else {
                            tracksList
                        }
                    }
                    .padding(.top, Theme.Layout.sectionSpacing - 8)
                }
                .padding(.bottom, Theme.Layout.bottomClearance)
            }
            .scrollIndicators(.hidden)
        }
        .overlay(alignment: .topLeading) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .contentShape(Circle())
            }
            .buttonStyle(GlassCircleButtonStyle())
            .accessibilityLabel("Назад")
            .padding(.leading, Theme.Layout.screenInset)
            .padding(.top, 52)
        }
        .navigationBarHidden(true)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $artistDestination) { dest in
            ArtistView(destination: dest)
        }
        .task {
            await loadTracks()
        }
        .sheet(isPresented: $isShowingEditSheet) {
            PlaylistEditView(playlist: album) { updatedAlbum in
                playlistTitle = updatedAlbum.title
                playlistDescription = updatedAlbum.artist
                playlistCoverURL = updatedAlbum.artworkURL
            } onDelete: {
                dismiss()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            CachedAsyncImage(url: playlistCoverURL) { phase in
                if let image = phase.image {
                    image
                        .resizable()
                        .scaledToFill()
                } else if phase.error != nil || playlistCoverURL == nil {
                    fallbackCover
                } else {
                    Theme.Palette.muted
                }
            }
            .frame(width: 168, height: 168)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(playlistTitle)
                    .font(Theme.Typography.largeTitle)
                    .tracking(-0.4)
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .lineLimit(2)

                if !playlistDescription.isEmpty {
                    Text(playlistDescription)
                        .font(Theme.Typography.secondary)
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .lineLimit(2)
                }

                if let trackCountText {
                    Text(trackCountText)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.textTertiary)
                        .padding(.top, 2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Layout.screenInset)
    }

    private var fallbackCover: some View {
        ZStack {
            Theme.Palette.muted
            Image(systemName: "music.note.list")
                .font(.system(size: 44))
                .foregroundStyle(Theme.Palette.textTertiary)
        }
    }

    private var controlsSection: some View {
        HStack(spacing: 8) {
            PlayAllButton(disabled: tracks.isEmpty) {
                app.audio.play(queue: tracks, startAt: 0)
            }

            PillIconButton(systemImage: "shuffle") {
                let shuffled = tracks.shuffled()
                guard !shuffled.isEmpty else { return }
                app.audio.play(queue: shuffled, startAt: 0)
            }
            .disabled(tracks.isEmpty)
            .opacity(tracks.isEmpty ? 0.5 : 1)
            .accessibilityLabel("Перемешать")

            if album.source == .other {
                PillIconButton(systemImage: "pencil") {
                    isShowingEditSheet = true
                }
                .accessibilityLabel("Редактировать плейлист")
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Layout.screenInset)
    }

    private var tracksList: some View {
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
                    onRemoveTrack: album.source == .other ? {
                        Task {
                            await app.library.removeTrack(track, from: album)
                            withAnimation {
                                self.tracks.removeAll { $0.id == track.id }
                            }
                        }
                    } : nil,
                    onArtistTap: {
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

    private var emptyState: some View {
        EmptyStateView(
            systemImage: "music.note.list",
            title: "В плейлисте нет треков",
            message: album.source == .other ? "Добавляйте треки через меню трека: «Добавить в плейлист»." : nil
        )
    }

    private func errorView(_ message: String) -> some View {
        EmptyStateView(
            systemImage: "exclamationmark.triangle",
            title: message
        ) {
            PillIconButton(systemImage: "arrow.clockwise", label: "Повторить") {
                Task { await loadTracks() }
            }
        }
    }

    private func loadTracks() async {
        isLoading = true
        errorMessage = nil
        do {
            let fetched = try await app.api.playlistTracks(
                id: album.id,
                source: album.source?.rawValue ?? "soundcloud"
            )
            self.tracks = fetched
        } catch {
            self.errorMessage = "Не удалось загрузить треки"
            print("[PlaylistDetail] Error loading tracks: \(error)")
        }
        isLoading = false
    }
}

struct PlayButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Capsule()
                    .fill(Color.white.opacity(configuration.isPressed ? 0.85 : 1.0))
            )
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .shadow(color: .white.opacity(configuration.isPressed ? 0.08 : 0.15), radius: 12, y: 4)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
