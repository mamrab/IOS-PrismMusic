//
//  ArtistView.swift
//  PrismMusic
//
//  Artist page, matching the web `artist-view.tsx`: blurred avatar
//  backdrop, avatar + name header, "Слушать" / follow buttons,
//  popular tracks and the albums grid.
//
//  Navigation: push via `NavigationLink(value: ArtistDestination(...))`
//  from TrackRowView, NowPlayingView, SearchView.
//

import SwiftUI

/// Lightweight navigation value for artist pages.
struct ArtistDestination: Hashable {
    let id: String
    let name: String
    let source: TrackSource
}

struct ArtistView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    let destination: ArtistDestination

    @State private var artistData: ArtistResponse?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showAllTracks = false

    private let popularLimit = 10
    @State private var isFollowingLocally: Bool? = nil

    var body: some View {
        ZStack(alignment: .top) {
            Theme.Palette.background
                .ignoresSafeArea()

            CoverBackdrop(url: avatarURL, height: 340)
                .ignoresSafeArea(edges: .top)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.top, 56) // room for the back button

                    if isLoading && artistData == nil {
                        LoadingStateView()
                    } else if let errorMessage {
                        errorState(errorMessage)
                    } else if let data = artistData {
                        tracksSection(data.tracks)
                            .padding(.top, Theme.Layout.sectionSpacing)

                        if !data.albums.isEmpty {
                            albumsSection(data.albums)
                                .padding(.top, Theme.Layout.sectionSpacing)
                        }
                    }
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
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .frame(width: 40, height: 40)
                    .prismGlassCircle()
                    .contentShape(Circle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Назад")
            .padding(.leading, Theme.Layout.screenInset)
            .padding(.top, 52)
        }
        .navigationBarHidden(true)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Album.self) { album in
            PlaylistDetailView(album: album)
        }
        .task {
            await loadArtist()
        }
    }

    // MARK: - Computed

    private var avatarURL: URL? {
        if let urlStr = artistData?.avatarUrl, !urlStr.isEmpty {
            return URL(string: urlStr)
        }
        return nil
    }

    private var followersText: String? {
        guard let count = artistData?.followers, count > 0 else { return nil }
        func short(_ value: Double) -> String {
            let text = String(format: "%.1f", value)
            let trimmed = text.hasSuffix(".0") ? String(text.dropLast(2)) : text
            return trimmed.replacingOccurrences(of: ".", with: ",")
        }
        if count >= 1_000_000 {
            return "\(short(Double(count) / 1_000_000)) млн подписчиков"
        } else if count >= 1_000 {
            return "\(short(Double(count) / 1_000)) тыс. подписчиков"
        }
        return "\(count) \(pluralRu(count, "подписчик", "подписчика", "подписчиков"))"
    }

    /// Source · city · followers, joined like the web meta line.
    private var metaLine: String {
        var parts: [String] = [destination.source.label]
        if let city = artistData?.city, !city.isEmpty {
            parts.append(city)
        }
        if let followers = followersText {
            parts.append(followers)
        }
        return parts.joined(separator: " · ")
    }

    private var isFollowing: Bool {
        if let local = isFollowingLocally {
            return local
        }
        let userId = app.settings.userId
        guard !userId.isEmpty else { return false }
        if let followerIds = artistData?.settings?.followerIds {
            return followerIds.contains(userId)
        }
        return false
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center, spacing: 16) {
                avatar
                    .frame(width: 96, height: 96)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(artistData?.name ?? destination.name)
                        .font(Theme.Typography.largeTitle)
                        .tracking(-0.4)
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Text(metaLine)
                        .font(Theme.Typography.secondary)
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                PlayAllButton(disabled: (artistData?.tracks ?? []).isEmpty) {
                    if let tracks = artistData?.tracks, !tracks.isEmpty {
                        app.audio.play(queue: tracks, startAt: 0)
                    }
                }

                if app.settings.isLoggedIn && artistData != nil {
                    Button {
                        Task {
                            await toggleFollow()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if isFollowing {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            Text(isFollowing ? "Вы подписаны" : "Подписаться")
                                .font(.system(size: 14, weight: .medium))
                        }
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background(Capsule().fill(Theme.Palette.surfaceElevated))
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityAddTraits(isFollowing ? .isSelected : [])
                }
            }
        }
        .padding(.horizontal, Theme.Layout.screenInset)
    }

    private var avatar: some View {
        ZStack {
            Theme.Palette.muted
            if let url = avatarURL {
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
    }

    private var avatarPlaceholder: some View {
        Image(systemName: "music.mic")
            .font(.system(size: 30))
            .foregroundStyle(Theme.Palette.textTertiary)
    }

    // MARK: - Tracks section

    private func tracksSection(_ tracks: [Track]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading(title: "Популярные треки") {
                if tracks.count > popularLimit {
                    Button {
                        withAnimation(Theme.Motion.standard) {
                            showAllTracks.toggle()
                        }
                    } label: {
                        Text(showAllTracks ? "Свернуть" : "Все \(tracks.count)")
                            .font(Theme.Typography.secondary)
                            .foregroundStyle(Theme.Palette.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            if tracks.isEmpty {
                Text("Треков нет")
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .padding(.horizontal, Theme.Layout.screenInset)
                    .padding(.vertical, 8)
            } else {
                let displayTracks = showAllTracks ? tracks : Array(tracks.prefix(popularLimit))

                LazyVStack(spacing: 0) {
                    ForEach(displayTracks) { track in
                        TrackRowView(
                            track: track,
                            isPlaying: app.audio.currentTrack?.id == track.id && app.audio.isPlaying,
                            onTap: {
                                if let idx = tracks.firstIndex(of: track) {
                                    app.audio.play(queue: tracks, startAt: idx)
                                }
                            },
                            onLikeToggle: { app.library.toggleLike(track) },
                            liked: app.library.isLiked(track)
                        )
                    }
                }
                .padding(.horizontal, Theme.Layout.screenInset)
            }
        }
    }

    // MARK: - Albums section

    private func albumsSection(_ dtos: [ArtistAlbumDTO]) -> some View {
        let albums = dtos.map { $0.toAlbum }
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeading("Альбомы и релизы")

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12)
                ],
                spacing: 18
            ) {
                ForEach(albums) { album in
                    NavigationLink(value: album) {
                        VStack(alignment: .leading, spacing: 8) {
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .overlay {
                                    albumCover(album.artworkURL)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(album.title)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(Theme.Palette.textPrimary)
                                    .lineLimit(1)
                                Text(album.artist)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.Palette.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(.horizontal, Theme.Layout.screenInset)
        }
    }

    private func albumCover(_ url: URL?) -> some View {
        ZStack {
            Theme.Palette.muted
            if let url {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        albumPlaceholder
                    }
                }
            } else {
                albumPlaceholder
            }
        }
    }

    private var albumPlaceholder: some View {
        Image(systemName: "music.note")
            .font(.system(size: 28))
            .foregroundStyle(Theme.Palette.textTertiary)
    }

    // MARK: - States

    private func errorState(_ message: String) -> some View {
        EmptyStateView(systemImage: "exclamationmark.circle", title: message) {
            Button {
                Task { await loadArtist() }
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

    // MARK: - Loading

    private func loadArtist() async {
        isLoading = true
        errorMessage = nil
        do {
            let response = try await app.api.artist(
                id: destination.id,
                source: destination.source.rawValue,
                userId: app.settings.userId
            )
            self.artistData = response
            self.isFollowingLocally = nil
        } catch {
            print("[ArtistView] Fetch by ID \(destination.id) failed: \(error). Attempting resolution by name: \(destination.name)")
            if destination.source == .soundcloud || destination.source == .spotify || destination.source == .yandex {
                do {
                    let searchRes = try await app.api.search(query: destination.name)
                    if let matched = searchRes.artists?.first(where: { 
                        $0.name.localizedCaseInsensitiveCompare(destination.name) == .orderedSame && 
                        $0.source == destination.source.rawValue 
                    }) ?? searchRes.artists?.first(where: { 
                        $0.name.localizedCaseInsensitiveCompare(destination.name) == .orderedSame 
                    }) ?? searchRes.artists?.first {
                        print("[ArtistView] Resolved artist name \(destination.name) to ID: \(matched.id) on \(matched.source)")
                        let response = try await app.api.artist(
                            id: matched.id,
                            source: matched.source,
                            userId: app.settings.userId
                        )
                        self.artistData = response
                        self.isFollowingLocally = nil
                        isLoading = false
                        return
                    }
                } catch {
                    print("[ArtistView] Resolution by name failed: \(error)")
                }
            }
            self.errorMessage = "Не удалось загрузить информацию об артисте"
            print("[ArtistView] Error: \(error)")
        }
        isLoading = false
    }

    private func toggleFollow() async {
        let userId = app.settings.userId
        guard !userId.isEmpty else { return }
        guard let data = artistData else { return }
        
        let currentStatus = isFollowing
        isFollowingLocally = !currentStatus
        
        do {
            let res = try await app.api.toggleFollowArtist(
                userId: userId,
                artistId: data.id,
                source: destination.source.rawValue,
                name: data.name,
                avatarUrl: data.avatarUrl
            )
            isFollowingLocally = res.isFollowing
            
            // Background reload to update UI state
            let response = try await app.api.artist(
                id: destination.id,
                source: destination.source.rawValue,
                userId: userId
            )
            self.artistData = response
            self.isFollowingLocally = nil
        } catch {
            isFollowingLocally = currentStatus
            print("[ArtistView] Toggle follow failed: \(error)")
        }
    }
}
