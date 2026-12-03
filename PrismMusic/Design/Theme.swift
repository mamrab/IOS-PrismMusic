//
//  Theme.swift
//  PrismMusic
//
//  Design tokens copied from the web app's dark theme (app/globals.css):
//  neutral greys, white as the primary action colour, Geist-like system
//  type without the rounded design, and the shared easing curves.
//

import SwiftUI
import UIKit

enum Theme {
    // MARK: - Colours

    enum Palette {
        /// --background, oklch(0.145 0 0).
        static let background = Color(red: 0.039, green: 0.039, blue: 0.039)
        /// --card, oklch(0.205 0 0).
        static let card = Color(red: 0.090, green: 0.090, blue: 0.090)
        /// --secondary / --muted, oklch(0.269 0 0).
        static let muted = Color(red: 0.149, green: 0.149, blue: 0.149)
        /// Translucent fills for chips, inputs and pressed rows (foreground/6%, /8%).
        static let surface = Color.white.opacity(0.06)
        static let surfaceElevated = Color.white.opacity(0.08)
        /// --foreground.
        static let textPrimary = Color(white: 0.98)
        /// --muted-foreground, oklch(0.708 0 0).
        static let textSecondary = Color(white: 0.63)
        /// Quieter labels: counters, durations.
        static let textTertiary = Color(white: 0.45)
        /// --border, white at 10%.
        static let border = Color.white.opacity(0.10)
        /// Liked heart, same rose-500 as on the web.
        static let liked = Color(red: 0.957, green: 0.247, blue: 0.369)
        /// --destructive.
        static let destructive = Color(red: 0.98, green: 0.39, blue: 0.36)
    }

    // MARK: - Typography

    enum Typography {
        /// Page title (ViewHeader), text-2xl/3xl semibold.
        static let largeTitle = Font.system(size: 28, weight: .semibold)
        /// Section title, text-lg semibold.
        static let title = Font.system(size: 19, weight: .semibold)
        /// Track titles and list rows.
        static let body = Font.system(size: 15, weight: .medium)
        /// Supporting copy, artist names.
        static let secondary = Font.system(size: 14, weight: .regular)
        /// Small labels and counters.
        static let caption = Font.system(size: 12, weight: .medium)
    }

    // MARK: - Animations

    enum Motion {
        /// Web: `cubic-bezier(0.32, 0.72, 0, 1)`.
        static let apple = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.5)
        /// Slower variant for the full-screen player.
        static let appleLong = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.7)
        /// Web: `cubic-bezier(0.4, 0, 0.2, 1)`.
        static let standard = Animation.timingCurve(0.4, 0, 0.2, 1, duration: 0.3)
        /// Button presses and toggles.
        static let snap = Animation.interpolatingSpring(stiffness: 220, damping: 22)
    }

    // MARK: - Layout

    enum Layout {
        /// Page padding, px-4 on the web.
        static let screenInset: CGFloat = 16
        /// Gap between sections.
        static let sectionSpacing: CGFloat = 28
        /// Inner padding of cards.
        static let cardInset: CGFloat = 14
        /// Cards, panels, sheets.
        static let cornerLarge: CGFloat = 16
        /// Covers in grids, inputs.
        static let cornerMedium: CGFloat = 12
        /// Covers in track rows (rounded-md).
        static let cornerSmall: CGFloat = 6
        /// Room under scrolling content for the mini player and the tab bar.
        static let bottomClearance: CGFloat = 150
    }
}

extension Color {
    static let emerald = Color(red: 0.05, green: 0.78, blue: 0.43)
}

@MainActor
enum HapticFeedback {
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }

    static func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
    }
}
