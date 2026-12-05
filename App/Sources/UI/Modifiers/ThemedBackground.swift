import SwiftUI
import Themes

/// Fills the background with a theme role's color and image, guards the content with a card in the role's color over
/// the image, and hides scrollable views' own background unless the role shows nothing.
private struct ThemedBackground: ViewModifier {
    @Environment(\.palette) private var palette
    @Environment(\.images) private var images
    @Environment(\.colorScheme) private var colorScheme
    let role: Palette.Role

    func body(content: Content) -> some View {
        let image = images.image(role, scheme: colorScheme)
        content
            .scrollContentBackground(palette.isClear(role, scheme: colorScheme) && image == nil ? .automatic : .hidden)
            .background {
                if image != nil {
                    ConcentricRectangle()
                        .fill(palette[role])
                        .contentMargins(for: .container)
                }
            }
            .background { image?.resizable(resizingMode: .tile).ignoresSafeArea() }
            .background(palette[role])
    }
}

extension View {
    /// Fills this view's background, safe area included, with a theme role's color and tiles the role's image over it.
    ///
    /// With an image, a card in the role's color covers the image inside the container's margins. Scrollable views keep
    /// their own background only when the role shows nothing.
    ///
    /// - Parameter role: The role whose color and image fill the background, which is the page background unless a
    ///   column names another role.
    /// - Returns: The view on the role's background.
    func themedBackground(_ role: Palette.Role = .background) -> some View {
        modifier(ThemedBackground(role: role))
    }
}
