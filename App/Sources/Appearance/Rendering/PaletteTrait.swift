import SwiftUI
import Themes

/// A UIKit trait that holds a palette, so UIKit redraws colors that read it when the palette changes.
nonisolated struct PaletteTrait: UITraitDefinition {
    static let defaultValue = RenderedPalette.original
    static let affectsColorAppearance = true

    private static let colors = Dictionary(
        uniqueKeysWithValues: Palette.Role.allCases.map { role in
            let color = UIColor { traits in UIColor(traits[PaletteTrait.self][role]).resolvedColor(with: traits) }
            return (role, SwiftUI.Color(uiColor: color))
        }
    )

    /// Returns the color for a role, which UIKit resolves from the palette in the trait collection.
    ///
    /// - Parameter role: The palette role.
    /// - Returns: A color that follows the palette in the trait collection.
    static func color(_ role: Palette.Role) -> SwiftUI.Color {
        // swift-format-ignore: NeverForceUnwrap
        colors[role]!
    }
}
