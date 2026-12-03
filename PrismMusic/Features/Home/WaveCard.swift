//
//  WaveCard.swift
//  PrismMusic
//
//  "Моя волна" on the home screen, like the card on the web home page:
//  play/pause, what's playing, mood chips and the wave settings.
//

import SwiftUI

struct WaveCard: View {
    @Environment(AppState.self) private var app
    @State private var showSettings = false

    private var audio: AudioPlayer { app.audio }
    /// The account's wave is on (a wave by track counts as "not ours" here,
    /// the play button then starts the account's wave, as on the web).
    private var ownWaveActive: Bool { audio.isWaveActive && audio.waveSeed == nil }
    private var ownWavePlaying: Bool { ownWaveActive && audio.isPlaying }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Button(action: togglePlay) {
                    ZStack {
                        Circle().fill(Theme.Palette.textPrimary)
                        if audio.isStartingWave && audio.waveSeed == nil && !ownWaveActive {
                            ProgressView().tint(Theme.Palette.background)
                        } else {
                            Image(systemName: ownWavePlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(Theme.Palette.background)
                                .offset(x: ownWavePlaying ? 0 : 2)
                                .contentTransition(.symbolEffect(.replace))
                        }
                    }
                    .frame(width: 52, height: 52)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(ownWavePlaying ? "Пауза" : "Слушать Мою волну")

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("Моя волна")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.Palette.textPrimary)
                        if audio.isWaveActive && audio.isPlaying {
                            Circle()
                                .fill(app.accentColor)
                                .frame(width: 6, height: 6)
                            Text("в эфире")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(app.accentColor)
                        }
                    }
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if audio.isWaveActive {
                    Button {
                        audio.next()
                        HapticFeedback.impact(.light)
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.Palette.textSecondary)
                            .frame(width: 38, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Следующий трек")
                }

                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .frame(width: 38, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Настройки волны")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(WaveSettings.Mood.allCases) { mood in
                        let selected = audio.waveSettings.mood == mood
                        Button {
                            pick(mood)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: mood.systemImage)
                                    .font(.system(size: 12, weight: .semibold))
                                Text(mood.label)
                                    .font(.system(size: 14, weight: .medium))
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 34)
                            .foregroundStyle(selected ? Theme.Palette.background : Theme.Palette.textSecondary)
                            .background(Capsule().fill(selected ? Theme.Palette.textPrimary : Theme.Palette.surface))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
        }
        .padding(Theme.Layout.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .prismGlass(cornerRadius: Theme.Layout.cornerLarge)
        .padding(.horizontal, Theme.Layout.screenInset)
        .sheet(isPresented: $showSettings) {
            WaveSettingsSheet()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var subtitle: String {
        if audio.isWaveActive, let track = audio.currentTrack {
            return "\(track.title) · \(track.artist)"
        }
        return app.settings.isLoggedIn
            ? "По вашим лайкам и истории"
            : "Войдите, чтобы волна учитывала ваши лайки"
    }

    private func togglePlay() {
        HapticFeedback.impact(.light)
        if ownWaveActive {
            audio.togglePlay()
        } else {
            Task { await audio.startWave() }
        }
    }

    /// A mood chip starts the wave with that mood, or restarts it.
    private func pick(_ mood: WaveSettings.Mood) {
        HapticFeedback.impact(.light)
        if audio.waveSettings.mood == mood && ownWaveActive {
            audio.togglePlay()
            return
        }
        audio.waveSettings.mood = mood
        Task { await audio.startWave() }
    }
}

/// Character and language of the wave. Applied when the sheet closes.
struct WaveSettingsSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var draft = WaveSettings()
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    group(title: "Настроение") {
                        SegmentedTabs(
                            tabs: WaveSettings.Mood.allCases.map { SegmentedTab(id: $0, label: $0.label) },
                            selection: $draft.mood
                        )
                    }
                    group(title: "Характер") {
                        SegmentedTabs(
                            tabs: WaveSettings.Diversity.allCases.map { SegmentedTab(id: $0, label: $0.label) },
                            selection: $draft.diversity
                        )
                    }
                    group(title: "Язык") {
                        SegmentedTabs(
                            tabs: WaveSettings.Language.allCases.map { SegmentedTab(id: $0, label: $0.label) },
                            selection: $draft.language
                        )
                    }
                }
                .padding(.vertical, 16)
            }
            .background(Theme.Palette.background.ignoresSafeArea())
            .navigationTitle("Настройки волны")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if !loaded {
                draft = app.audio.waveSettings
                loaded = true
            }
        }
        .onDisappear(perform: apply)
    }

    private func group<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.Palette.textSecondary)
                .padding(.horizontal, Theme.Layout.screenInset)
            content()
        }
    }

    /// Saves the choice; a running wave of the account restarts with it.
    private func apply() {
        let audio = app.audio
        guard draft != audio.waveSettings else { return }
        audio.waveSettings = draft
        if audio.isWaveActive && audio.waveSeed == nil {
            Task { await audio.startWave() }
        }
    }
}
