import Observation
import SwiftUI
import Themes

/// A theme's light and dark colors as SwiftUI colors that follow the color scheme and lift layers in dark elevated
/// content, such as sheets and popovers.
nonisolated struct RenderedPalette: Equatable {
    /// The original appearance's colors.
    static let original = RenderedPalette(OriginalAppearance.tokens.colors)

    /// The roles that dark elevated content lifts.
    private static let layers: Set<Palette.Role> = [.background, .surface, .separator, .sidebar]

    private let colors: Colors
    private let rendered: [Palette.Role: SwiftUI.Color]

    var background: SwiftUI.Color { self[.background] }
    var surface: SwiftUI.Color { self[.surface] }
    var primary: SwiftUI.Color { self[.primary] }
    var onPrimary: SwiftUI.Color { self[.onPrimary] }
    var secondary: SwiftUI.Color { self[.secondary] }
    var onSecondary: SwiftUI.Color { self[.onSecondary] }
    var destructive: SwiftUI.Color { self[.destructive] }
    var onDestructive: SwiftUI.Color { self[.onDestructive] }
    var border: SwiftUI.Color { self[.border] }

    /// Creates SwiftUI colors from a theme's light and dark palettes.
    ///
    /// - Parameter colors: The theme's light and dark palettes.
    init(_ colors: Colors) {
        self.colors = colors
        rendered = Dictionary(
            uniqueKeysWithValues: Palette.Role.allCases.map { role in
                let color = UIColor { traits in
                    let dark = traits.userInterfaceStyle == .dark
                    let elevated = dark && traits.userInterfaceLevel == .elevated && Self.layers.contains(role)
                    let palette = dark ? colors.dark : colors.light
                    return palette[role].uiColor(elevated: elevated).resolvedColor(with: traits)
                }
                return (role, SwiftUI.Color(uiColor: color))
            }
        )
    }

    /// Returns whether two palettes have the same light and dark colors.
    ///
    /// Rendered colors aren't compared: each wraps its own UIKit color provider, which never equals another, so
    /// palettes made from the same colors would otherwise differ.
    ///
    /// - Parameters:
    ///   - lhs: A palette to compare.
    ///   - rhs: Another palette to compare.
    /// - Returns: `true` when both palettes come from the same colors.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.colors == rhs.colors
    }

    /// The SwiftUI color for a role.
    subscript(role: Palette.Role) -> SwiftUI.Color {
        // swift-format-ignore: NeverForceUnwrap
        rendered[role]!
    }

    /// Returns whether a role's color is clear in an appearance.
    ///
    /// - Parameters:
    ///   - role: The role.
    ///   - scheme: The light or dark appearance.
    /// - Returns: `true` when the role's color is clear.
    func isClear(_ role: Palette.Role, scheme: ColorScheme) -> Bool {
        (scheme == .dark ? colors.dark : colors.light)[role] == .system(.clear)
    }
}

/// A theme's light and dark images as SwiftUI images.
nonisolated struct RenderedImages: Equatable {
    /// The original appearance's images.
    static let original = RenderedImages(OriginalAppearance.images)

    private let data: Images
    private let images: [ColorScheme: [Palette.Role: Image]]

    /// Creates SwiftUI images from a theme's image data.
    ///
    /// - Parameter data: The PNG or JPEG data of the theme's images, by appearance and role.
    init(_ data: Images) {
        self.data = data
        images = [.light: data.light, .dark: data.dark].mapValues { roles in
            roles.compactMapValues { UIImage(data: $0, scale: 3).map(Image.init(uiImage:)) }
        }
    }

    /// Returns whether two sets of images come from the same data.
    ///
    /// Decoded images aren't compared: each decode makes a new image, which never equals another.
    ///
    /// - Parameters:
    ///   - lhs: Images to compare.
    ///   - rhs: Other images to compare.
    /// - Returns: `true` when both come from the same image data.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.data == rhs.data
    }

    /// Returns a role's image for an appearance.
    ///
    /// - Parameters:
    ///   - role: The role.
    ///   - scheme: The light or dark appearance.
    /// - Returns: The image that repeats over the role's color, at three pixels per point, or `nil` when the role has none.
    func image(_ role: Palette.Role, scheme: ColorScheme) -> Image? {
        images[scheme]?[role]
    }
}

nonisolated private extension Themes.Color {
    /// Returns the UIKit color for this theme color.
    ///
    /// - Parameter elevated: Whether the color is a dark elevated layer, which lifts an sRGB color toward white.
    /// - Returns: The UIKit color.
    func uiColor(elevated: Bool) -> UIColor {
        switch self {
        case .system(let name): return name.uiColor
        case .srgb(let red, let green, let blue):
            let lift: CGFloat = elevated ? 0.08 : 0
            func channel(_ value: UInt8) -> CGFloat { CGFloat(value) / 255 * (1 - lift) + lift }
            return UIColor(red: channel(red), green: channel(green), blue: channel(blue), alpha: 1)
        }
    }
}

nonisolated private extension Themes.Color.System {
    /// The UIKit semantic color for this system color name.
    var uiColor: UIColor {
        switch self {
        case .label: .label
        case .secondaryLabel: .secondaryLabel
        case .tertiaryLabel: .tertiaryLabel
        case .quaternaryLabel: .quaternaryLabel
        case .systemFill: .systemFill
        case .secondarySystemFill: .secondarySystemFill
        case .tertiarySystemFill: .tertiarySystemFill
        case .quaternarySystemFill: .quaternarySystemFill
        case .placeholderText: .placeholderText
        case .tintColor: .tintColor
        case .systemBackground: .systemBackground
        case .secondarySystemBackground: .secondarySystemBackground
        case .tertiarySystemBackground: .tertiarySystemBackground
        case .systemGroupedBackground: .systemGroupedBackground
        case .secondarySystemGroupedBackground: .secondarySystemGroupedBackground
        case .tertiarySystemGroupedBackground: .tertiarySystemGroupedBackground
        case .separator: .separator
        case .opaqueSeparator: .opaqueSeparator
        case .link: .link
        case .systemBlue: .systemBlue
        case .systemBrown: .systemBrown
        case .systemCyan: .systemCyan
        case .systemGreen: .systemGreen
        case .systemIndigo: .systemIndigo
        case .systemMint: .systemMint
        case .systemOrange: .systemOrange
        case .systemPink: .systemPink
        case .systemPurple: .systemPurple
        case .systemRed: .systemRed
        case .systemTeal: .systemTeal
        case .systemYellow: .systemYellow
        case .systemGray: .systemGray
        case .systemGray2: .systemGray2
        case .systemGray3: .systemGray3
        case .systemGray4: .systemGray4
        case .systemGray5: .systemGray5
        case .systemGray6: .systemGray6
        case .black: .black
        case .white: .white
        case .clear: .clear
        }
    }
}

/// A window's theme, ready to render.
@MainActor @Observable final class RenderedAppearance {
    private(set) var palette = RenderedPalette.original
    private(set) var images = RenderedImages.original
    private(set) var fontDesign = Font.Design(OriginalAppearance.tokens.fontDesign)

    /// Loads a theme, falling back to the original appearance on failure.
    ///
    /// - Parameters:
    ///   - entry: The theme, or `nil` for the original appearance.
    ///   - catalog: The catalog that holds the theme.
    /// - Throws: A package read or cancellation error.
    func load(_ entry: ThemeEntry?, catalog: any ThemeCatalogProviding) async throws {
        do {
            var tokens = OriginalAppearance.tokens
            var images = OriginalAppearance.images
            if let entry, entry.id != OriginalAppearance.id {
                let pack = try await catalog.pack(for: entry)
                tokens = tokens.applying(pack)
                images = pack.images
            }
            try Task.checkCancellation()
            apply(tokens, images: images)
        } catch {
            if !Task.isCancelled {
                apply(OriginalAppearance.tokens, images: OriginalAppearance.images)
            }
            throw error
        }
    }

    /// Sets the palette, the images, and the font design from resolved tokens and the theme's images.
    ///
    /// - Parameters:
    ///   - tokens: The resolved theme tokens.
    ///   - images: The theme's images.
    private func apply(_ tokens: Tokens, images: Images) {
        palette = RenderedPalette(tokens.colors)
        self.images = RenderedImages(images)
        fontDesign = Font.Design(tokens.fontDesign)
    }
}

private extension Font.Design {
    /// Creates a SwiftUI font design from a theme font design.
    ///
    /// - Parameter design: The theme font design.
    init(_ design: FontDesign) {
        self = switch design {
        case .default: .default
        case .rounded: .rounded
        case .serif: .serif
        case .monospaced: .monospaced
        }
    }
}
