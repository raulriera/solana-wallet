import SwiftUI

/// Copies the palette between the SwiftUI environment and ``PaletteTrait``.
nonisolated private struct PaletteTraitKey: UITraitBridgedEnvironmentKey {
    static let defaultValue = PaletteTrait.defaultValue

    static func read(from traitCollection: UITraitCollection) -> RenderedPalette {
        traitCollection[PaletteTrait.self]
    }

    static func write(to mutableTraits: inout any UIMutableTraits, value: RenderedPalette) {
        mutableTraits[PaletteTrait.self] = value
    }
}

nonisolated extension EnvironmentValues {
    /// The palette in the UIKit trait collection, which colors from ``PaletteTrait`` resolve from.
    var paletteTrait: RenderedPalette {
        get { self[PaletteTraitKey.self] }
        set { self[PaletteTraitKey.self] = newValue }
    }
}
