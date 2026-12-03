//
//  GlassMaterial.swift
//  PrismMusic
//
//  Surfaces shared by every screen. The names stay from the glass era so
//  callers don't change; the look now follows the web cards: flat neutral
//  fill, 10% white hairline.
//

import SwiftUI

extension View {
    /// Card surface (bg-card + border). `tint` colours the fill lightly.
    @ViewBuilder
    func prismGlass(cornerRadius: CGFloat? = nil, tint: Color? = nil) -> some View {
        let fill = tint?.opacity(0.18) ?? Theme.Palette.card
        if let radius = cornerRadius {
            self.background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(Theme.Palette.border, lineWidth: 0.5)
                    )
            )
        } else {
            self.background(
                Rectangle()
                    .fill(fill)
                    .overlay(alignment: .top) {
                        Rectangle().fill(Theme.Palette.border).frame(height: 0.5)
                    }
            )
        }
    }

    /// Round buttons and avatars.
    func prismGlassCircle(tint: Color? = nil) -> some View {
        self.background(
            Circle()
                .fill(tint?.opacity(0.18) ?? Theme.Palette.surfaceElevated)
        )
    }

    /// Pills, chips, search fields.
    func prismGlassCapsule(tint: Color? = nil) -> some View {
        self.background(
            Capsule()
                .fill(tint?.opacity(0.18) ?? Theme.Palette.surface)
        )
    }

    /// Grouped block of rows, like the settings cards on the web.
    func prismCard(padding: CGFloat = Theme.Layout.cardInset) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .prismGlass(cornerRadius: Theme.Layout.cornerLarge)
    }
}
