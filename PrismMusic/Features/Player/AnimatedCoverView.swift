//
//  AnimatedCoverView.swift
//  PrismMusic
//
//  Cover of the full-screen player:
//   - square cover, 12pt corners, hairline border, one soft shadow
//   - gyroscope tilt when "animated cover" is on in the settings
//   - shrinks a little on pause (1.0 playing, 0.9 paused)
//

import SwiftUI
import CoreMotion

struct AnimatedCoverView: View {
    @Environment(AppState.self) private var app

    let track: Track?
    let isPlaying: Bool
    /// Side length in points. Square aspect enforced.
    let size: CGFloat

    @StateObject private var motion = MotionManager.shared

    private var animatedCoverEnabled: Bool {
        app.settings.animatedCover
    }

    var body: some View {
        ZStack {
            artwork
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                        .strokeBorder(Theme.Palette.border, lineWidth: 0.5)
                )
                .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
                .scaleEffect(isPlaying ? 1.0 : 0.9)
                .rotation3DEffect(
                    animatedCoverEnabled ? .degrees(motion.pitch * 6) : .zero,
                    axis: (x: 1, y: 0, z: 0),
                    perspective: 0.3
                )
                .rotation3DEffect(
                    animatedCoverEnabled ? .degrees(motion.roll * 6) : .zero,
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.3
                )
                .animation(.spring(response: 0.6, dampingFraction: 0.7), value: isPlaying)
        }
        .frame(width: size, height: size)
        .onAppear {
            if animatedCoverEnabled {
                motion.start()
            }
        }
        .onDisappear {
            motion.stop()
        }
        .onChange(of: animatedCoverEnabled) { _, enabled in
            if enabled {
                motion.start()
            } else {
                motion.stop()
            }
        }
    }

    // MARK: - Artwork loader

    @ViewBuilder
    private var artwork: some View {
        if let url = track?.artworkURL {
            CachedAsyncImage(url: url) { phase in
                ZStack {
                    if let image = phase.image {
                        image
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .transition(.opacity)
                    } else {
                        fallback
                            .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.35), value: phase.image != nil)
            }
            .id(url)
        } else {
            fallback
        }
    }

    private var fallback: some View {
        ZStack {
            Theme.Palette.muted
            Image(systemName: "music.note")
                .font(.system(size: size * 0.3, weight: .regular))
                .foregroundStyle(Theme.Palette.textTertiary)
        }
    }

}

// MARK: - Gyroscope Motion Manager

@MainActor
final class MotionManager: ObservableObject {
    static let shared = MotionManager()

    @Published private(set) var roll: Double = 0
    @Published private(set) var pitch: Double = 0

    private let manager = CMMotionManager()
    private var refCount = 0

    private init() {}

    func start() {
        refCount += 1
        guard refCount == 1, manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let roll = motion.attitude.roll
            let pitch = motion.attitude.pitch
            Task { @MainActor [weak self] in
                guard let self else { return }
                let alpha = 0.12
                self.roll = self.roll * (1 - alpha) + roll * alpha
                self.pitch = self.pitch * (1 - alpha) + pitch * alpha
            }
        }
    }

    func stop() {
        refCount = max(0, refCount - 1)
        if refCount == 0 && manager.isDeviceMotionActive {
            manager.stopDeviceMotionUpdates()
            roll = 0
            pitch = 0
        }
    }
}
