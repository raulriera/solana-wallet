import SwiftUI

/// Fills a rounded rectangle just outside the text with the background style, when one is set.
private struct TextGuard: ViewModifier {
    @Environment(\.backgroundStyle) private var style

    func body(content: Content) -> some View {
        content.background {
            if let style {
                RoundedRectangle(cornerRadius: 8).fill(style).padding(.horizontal, -8).padding(.vertical, -3)
            }
        }
    }
}

extension View {
    /// Puts the background style behind this text in a rounded rectangle that moves nothing.
    ///
    /// - Returns: The text with its guard.
    func textGuard() -> some View {
        modifier(TextGuard())
    }
}
