import SwiftUI
import Themes

/// A UIKit trait that holds a palette, so UIKit redraws colors that read it when the palette changes.
nonisolated struct PaletteTrait: UITraitDefinition {
    static let defaultValue = RenderedPalette.original
    static let affectsColorAppearance = true

    /// The separator color, which UIKit resolves from the palette in the trait collection.
    static let separator = SwiftUI.Color(
        uiColor: UIColor { traits in UIColor(traits[PaletteTrait.self][.separator]).resolvedColor(with: traits) }
    )
}
