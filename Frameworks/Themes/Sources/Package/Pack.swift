public import Foundation

/// A validated snapshot of a theme package.
public struct Pack: Sendable, Equatable {
    public var id: UUID { manifest.id }
    public var name: String { manifest.name }
    /// Every image file's complete PNG or JPEG data, by package-relative path.
    let assets: [String: Data]
    let manifest: Manifest

    /// The images the manifest declares, by appearance and role.
    public var images: Images {
        Images(
            light: manifest.assets[.light, default: [:]].compactMapValues { assets[$0] },
            dark: manifest.assets[.dark, default: [:]].compactMapValues { assets[$0] }
        )
    }

    /// Creates a pack from a validated manifest and its assets.
    ///
    /// - Parameters:
    ///   - manifest: The validated manifest.
    ///   - assets: The image files the manifest declares, by package-relative path.
    init(manifest: Manifest, assets: [String: Data]) {
        self.manifest = manifest
        self.assets = assets
    }
}

/// A theme's images for each appearance.
public struct Images: Sendable, Equatable {
    /// The roles that can show an image.
    static let roles: [Palette.Role] = [.background, .sidebar]

    /// The light appearance's PNG or JPEG data, by role.
    public let light: [Palette.Role: Data]
    /// The dark appearance's PNG or JPEG data, by role.
    public let dark: [Palette.Role: Data]

    /// Creates images from each appearance's image data.
    ///
    /// - Parameters:
    ///   - light: The light appearance's image data, by role.
    ///   - dark: The dark appearance's image data, by role.
    public init(light: [Palette.Role: Data], dark: [Palette.Role: Data]) {
        self.light = light
        self.dark = dark
    }
}
