//
//  ViewKit.swift
//  PrismMusic
//
//  Building blocks shared by the screens, ported from the web view kit
//  (components/music/view-kit.tsx): page header, section heading, the white
//  "Слушать" pill, empty state, pill tabs, cover backdrop, playing bars and
//  a short notice at the top of the screen.
//

import SwiftUI

// MARK: - Page header

struct ViewHeader<Actions: View>: View {
    let title: String
    var meta: String? = nil
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.Typography.largeTitle)
                    .tracking(-0.4)
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .lineLimit(1)
                if let meta, !meta.isEmpty {
                    Text(meta)
                        .font(Theme.Typography.secondary)
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) { actions() }
        }
        .padding(.horizontal, Theme.Layout.screenInset)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }
}

extension ViewHeader where Actions == EmptyView {
    init(title: String, meta: String? = nil) {
        self.init(title: title, meta: meta) { EmptyView() }
    }
}

// MARK: - Section heading

struct SectionHeading<Action: View>: View {
    let title: String
    @ViewBuilder var action: () -> Action

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Theme.Typography.title)
                .tracking(-0.2)
                .foregroundStyle(Theme.Palette.textPrimary)
            Spacer(minLength: 8)
            action()
        }
        .padding(.horizontal, Theme.Layout.screenInset)
        .padding(.bottom, 10)
    }
}

extension SectionHeading where Action == EmptyView {
    init(_ title: String) {
        self.init(title: title) { EmptyView() }
    }
}

// MARK: - Buttons

/// White pill with a play glyph, the main action of a list page.
struct PlayAllButton: View {
    var label: String = "Слушать"
    var systemImage: String = "play.fill"
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .bold))
                Text(label)
                    .font(.system(size: 15, weight: .semibold))
            }
            .padding(.horizontal, 20)
            .frame(height: 40)
            .foregroundStyle(Theme.Palette.background)
            .background(Capsule().fill(Theme.Palette.textPrimary))
        }
        .buttonStyle(PressableStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.5 : 1)
    }
}

/// Quiet round pill for secondary actions (shuffle, edit, add).
struct PillIconButton: View {
    let systemImage: String
    var label: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                if let label {
                    Text(label).font(.system(size: 14, weight: .medium))
                }
            }
            .padding(.horizontal, label == nil ? 0 : 14)
            .frame(minWidth: 40, minHeight: 40)
            .foregroundStyle(Theme.Palette.textPrimary)
            .background(Capsule().fill(Theme.Palette.surfaceElevated))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label ?? "")
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Empty state

struct EmptyStateView<Action: View>: View {
    let systemImage: String
    let title: String
    var message: String? = nil
    @ViewBuilder var action: () -> Action

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: systemImage)
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(Theme.Palette.textSecondary)
                .padding(.bottom, 12)
            Text(title)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.Palette.textPrimary)
                .multilineTextAlignment(.center)
            if let message, !message.isEmpty {
                Text(message)
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 300)
                    .padding(.top, 4)
            }
            action()
                .padding(.top, 16)
        }
        .padding(.horizontal, Theme.Layout.screenInset)
        .padding(.vertical, 56)
        .frame(maxWidth: .infinity)
    }
}

extension EmptyStateView where Action == EmptyView {
    init(systemImage: String, title: String, message: String? = nil) {
        self.init(systemImage: systemImage, title: title, message: message) { EmptyView() }
    }
}

/// Spinner with an optional caption, used while a page loads.
struct LoadingStateView: View {
    var label: String? = nil

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(Theme.Palette.textSecondary)
            if let label {
                Text(label)
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }
}

// MARK: - Pill tabs

struct SegmentedTab<ID: Hashable>: Identifiable {
    let id: ID
    let label: String
    var badge: Int? = nil
}

/// Horizontal section switcher, scrolls sideways when the labels don't fit.
struct SegmentedTabs<ID: Hashable>: View {
    let tabs: [SegmentedTab<ID>]
    @Binding var selection: ID

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(tabs) { tab in
                    let active = tab.id == selection
                    Button {
                        withAnimation(Theme.Motion.standard) { selection = tab.id }
                        HapticFeedback.impact(.light)
                    } label: {
                        HStack(spacing: 6) {
                            Text(tab.label)
                                .font(.system(size: 14, weight: .medium))
                            if let badge = tab.badge, badge > 0 {
                                Text("\(badge)")
                                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                                    .opacity(0.7)
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .foregroundStyle(active ? Theme.Palette.background : Theme.Palette.textSecondary)
                        .background(
                            Capsule().fill(active ? Theme.Palette.textPrimary : Theme.Palette.surface)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.horizontal, Theme.Layout.screenInset)
        }
    }
}

// MARK: - Cover backdrop

/// Blurred cover behind the top of a page, fades into the background.
struct CoverBackdrop: View {
    let url: URL?
    var height: CGFloat = 300

    var body: some View {
        ZStack {
            if let url {
                CachedAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFill()
                            .blur(radius: 40, opaque: true)
                            .saturation(1.4)
                            .brightness(-0.25)
                            .scaleEffect(1.1)
                            .transition(.opacity)
                    }
                }
                .id(url)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .clipped()
            }
            LinearGradient(
                colors: [Theme.Palette.background.opacity(0), Theme.Palette.background],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .animation(.easeInOut(duration: 1), value: url)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Playing indicator

/// Three bouncing bars, shown on the row of the track that is playing.
struct PlayingBars: View {
    var color: Color = Theme.Palette.textPrimary
    @State private var animate = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            bar(low: 0.45, high: 1.0, delay: 0)
            bar(low: 0.9, high: 0.35, delay: 0.15)
            bar(low: 0.55, high: 0.85, delay: 0.3)
        }
        .frame(width: 13, height: 14, alignment: .bottom)
        .onAppear { animate = true }
        .accessibilityLabel("Играет")
    }

    private func bar(low: CGFloat, high: CGFloat, delay: Double) -> some View {
        RoundedRectangle(cornerRadius: 1.5)
            .fill(color)
            .frame(width: 3, height: 14 * (animate ? high : low))
            .animation(
                .easeInOut(duration: 0.45).repeatForever(autoreverses: true).delay(delay),
                value: animate
            )
    }
}

// MARK: - Cover thumbnail

/// Square cover with a note glyph while it loads or when there is none.
struct CoverThumb: View {
    let url: URL?
    var size: CGFloat = 44
    var cornerRadius: CGFloat = Theme.Layout.cornerSmall

    var body: some View {
        ZStack {
            Theme.Palette.muted
            if let url {
                CachedAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var placeholder: some View {
        Image(systemName: "music.note")
            .font(.system(size: size * 0.32))
            .foregroundStyle(Theme.Palette.textTertiary)
    }
}

// MARK: - Notices

/// Short message at the top of the screen for things that went right or
/// didn't need a dialog ("Ссылка скопирована"). Errors that stop playback
/// still use the alert in RootView.
@Observable
@MainActor
final class NoticeCenter {
    static let shared = NoticeCenter()

    struct Notice: Identifiable, Equatable {
        let id = UUID()
        let text: String
        let isError: Bool
    }

    private(set) var current: Notice?
    private var hideTask: Task<Void, Never>?

    func show(_ text: String, isError: Bool = false) {
        let notice = Notice(text: text, isError: isError)
        current = notice
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled else { return }
            if self?.current?.id == notice.id { self?.current = nil }
        }
    }

    func dismiss() {
        hideTask?.cancel()
        current = nil
    }
}

struct NoticeOverlay: View {
    private var center = NoticeCenter.shared

    var body: some View {
        VStack {
            if let notice = center.current {
                HStack(spacing: 8) {
                    Image(systemName: notice.isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(notice.isError ? Theme.Palette.destructive : Theme.Palette.textPrimary)
                    Text(notice.text)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .lineLimit(2)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(Capsule().fill(Theme.Palette.muted))
                .overlay(Capsule().strokeBorder(Theme.Palette.border, lineWidth: 0.5))
                .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
                .padding(.horizontal, 24)
                .padding(.top, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
                .onTapGesture { center.dismiss() }
                .id(notice.id)
            }
            Spacer()
        }
        .animation(Theme.Motion.apple, value: center.current)
    }
}
