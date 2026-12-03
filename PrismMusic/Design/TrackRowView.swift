//
//  TrackRowView.swift
//  PrismMusic
//
//  Track row shared by every list, same layout as the web TrackList row:
//  44pt cover, title and artist, heart, "…" menu. The row that is playing
//  gets the bars over its cover and an accent title. Long press opens the
//  same menu.
//

import SwiftUI

struct TrackRowView: View {
    @Environment(AppState.self) private var app
    let track: Track
    let isPlaying: Bool
    var onTap: () -> Void
    var onLikeToggle: (() -> Void)?
    var liked: Bool = false
    var onRemoveTrack: (() -> Void)? = nil
    var onArtistTap: (() -> Void)? = nil

    private var isCurrent: Bool { app.audio.currentTrack?.id == track.id }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                CoverThumb(url: track.artworkURL, size: 44)
                    .overlay {
                        if isPlaying {
                            ZStack {
                                RoundedRectangle(cornerRadius: Theme.Layout.cornerSmall, style: .continuous)
                                    .fill(.black.opacity(0.5))
                                PlayingBars()
                            }
                        }
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(isCurrent ? app.accentColor : Theme.Palette.textPrimary)
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        if let source = track.source, source.hasCustomIcon {
                            Image(source.rawValue)
                                .resizable()
                                .renderingMode(.template)
                                .scaledToFit()
                                .frame(width: 10, height: 10)
                                .foregroundStyle(Theme.Palette.textTertiary)
                                .accessibilityLabel(source.label)
                        }
                        Text(track.artist)
                            .lineLimit(1)
                    }
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.Palette.textSecondary)
                }

                Spacer(minLength: 4)

                if let onLikeToggle {
                    Button {
                        onLikeToggle()
                        HapticFeedback.impact(.light)
                    } label: {
                        Image(systemName: liked ? "heart.fill" : "heart")
                            .font(.system(size: 17))
                            .foregroundStyle(liked ? Theme.Palette.liked : Theme.Palette.textSecondary)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityLabel(liked ? "Убрать из любимого" : "В любимое")
                }

                Menu {
                    menuItems
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .frame(width: 32, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Действия с треком")
            }
            .padding(.leading, Theme.Layout.screenInset - 8)
            .padding(.trailing, 4)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(TrackRowButtonStyle(highlighted: isCurrent))
        .padding(.horizontal, 8)
        .contextMenu { menuItems }
    }

    @ViewBuilder
    private var menuItems: some View {
        Button(action: onTap) {
            Label("Играть", systemImage: "play")
        }

        if app.networkMonitor.isConnected {
            Button {
                Task {
                    await app.audio.startStream(seed: track, client: app.api, userId: app.settings.userId)
                }
            } label: {
                Label("Моя волна по треку", systemImage: "waveform")
            }
        }

        if let onLikeToggle {
            Button(action: onLikeToggle) {
                Label(liked ? "Убрать из любимого" : "В любимое", systemImage: liked ? "heart.slash" : "heart")
            }
        }

        if app.networkMonitor.isConnected {
            ForEach(findTargets, id: \.self) { target in
                Button {
                    Task { await app.findAndReplace(track: track, targetSource: target) }
                } label: {
                    Label(target == .spotify ? "Найти на Spotify" : "Найти в Яндекс Музыке", systemImage: "magnifyingglass")
                }
            }
        }

        if app.settings.isLoggedIn && !app.library.playlists.isEmpty {
            Menu {
                ForEach(app.library.playlists) { playlist in
                    Button(playlist.title) {
                        Task { await app.library.addTrack(track, to: playlist) }
                    }
                }
            } label: {
                Label("Добавить в плейлист", systemImage: "plus")
            }
        }

        if let onArtistTap {
            Button(action: onArtistTap) {
                Label("К артисту", systemImage: "person")
            }
        }

        if let onRemoveTrack {
            Divider()
            Button(role: .destructive, action: onRemoveTrack) {
                Label("Убрать из плейлиста", systemImage: "trash")
            }
        }
    }

    /// Same pairs as on the web: Yandex → Spotify, Spotify → Yandex, SoundCloud → both.
    private var findTargets: [TrackSource] {
        switch track.source {
        case .yandex: [.spotify]
        case .spotify: [.yandex]
        case .soundcloud: [.spotify, .yandex]
        default: []
        }
    }
}

struct TrackRowButtonStyle: ButtonStyle {
    var highlighted: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.08 : (highlighted ? 0.05 : 0)))
            )
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
