//
//  MiniPlayerView.swift
//  PrismMusic
//
//  Compact player above the tab bar. Tap or swipe up opens Now Playing,
//  swipe sideways changes the track. A thin line at the bottom shows progress.
//

import SwiftUI

struct MiniPlayerView: View {
    @Environment(AppState.self) private var app
    let onExpand: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            CoverThumb(url: app.audio.currentTrack?.artworkURL, size: 42)

            VStack(alignment: .leading, spacing: 1) {
                Text(app.audio.currentTrack?.title ?? "—")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .lineLimit(1)
                Text(app.audio.currentTrack?.artist ?? "")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                app.audio.togglePlay()
            } label: {
                Image(systemName: app.audio.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 20))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .foregroundStyle(Theme.Palette.textPrimary)
            }
            .buttonStyle(.plain)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityLabel(app.audio.isPlaying ? "Пауза" : "Играть")

            Button {
                app.audio.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 17))
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
                    .foregroundStyle(Theme.Palette.textPrimary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Следующий трек")
        }
        .padding(.leading, 8)
        .padding(.trailing, 4)
        .padding(.vertical, 7)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.Palette.card.opacity(0.75))
                )
        }
        .overlay(alignment: .bottom) {
            GeometryReader { proxy in
                let frac = app.audio.duration > 0 ? min(1, app.audio.progress / app.audio.duration) : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12))
                    Capsule()
                        .fill(Theme.Palette.textPrimary)
                        .frame(width: max(0, proxy.size.width * frac))
                        .animation(.linear(duration: 0.25), value: frac)
                }
            }
            .frame(height: 2)
            .padding(.horizontal, 12)
            .padding(.bottom, 1)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.Palette.border, lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 10)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    if dy < -35 && abs(dx) < abs(dy) {
                        onExpand()
                    } else if abs(dx) > 40 && abs(dy) < abs(dx) {
                        if dx < 0 { app.audio.next() } else { app.audio.previous() }
                        HapticFeedback.impact(.light)
                    }
                }
        )
        .onTapGesture { onExpand() }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Открыть плеер")
    }
}
