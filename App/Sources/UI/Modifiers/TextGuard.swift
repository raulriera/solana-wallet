import SwiftUI

/// Puts the text guard color in a rounded rectangle just outside the text.
private struct TextGuard: ViewModifier {
    @Environment(\.textGuard) private var color

    func body(content: Content) -> some View {
        content.background {
            RoundedRectangle(cornerRadius: 8).fill(color).padding(.horizontal, -8).padding(.vertical, -3)
        }
    }
}

extension View {
    /// Puts the color of the theme background below this text behind it, so the text reads over the background's image.
    ///
    /// The color fills a rounded rectangle just outside the text and moves nothing. It's clear where no image shows.
    ///
    /// - Returns: The text with its guard.
    func textGuard() -> some View {
        modifier(TextGuard())
    }
}
