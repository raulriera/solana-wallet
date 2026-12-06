import Foundation
import SwiftUI
import Testing
import Themes
@testable import Pubkey

@MainActor @Suite(.timeLimit(.minutes(1)))
struct AppearanceRenderingTests {
    @Test func `Resolves independent light and dark variants`() async throws {
        let fixture = try CatalogFixture()
        defer { fixture.remove() }
        let source = try fixture.source(tokens: ["colors": [
            "light": ["primary": ["srgb": "#FF0000"]],
            "dark": ["primary": ["srgb": "#00FF00"]]
        ]])
        let catalog = ThemeCatalog(directory: fixture.directory)
        let entry = try await catalog.install(PackService().read(from: source))
        let rendered = RenderedAppearance()
        try await rendered.load(entry, catalog: catalog)
        fixture.remove()
        var environment = EnvironmentValues()
        environment.colorScheme = .light
        #expect(rendered.palette.primary.resolve(in: environment).description == "#FF0000FF")
        environment.colorScheme = .dark
        #expect(rendered.palette.primary.resolve(in: environment).description == "#00FF00FF")
    }

    @Test(arguments: [("default", Font.Design.default), ("rounded", .rounded), ("serif", .serif), ("monospaced", .monospaced)])
    func `Renders the theme's font design`(token: String, design: Font.Design) async throws {
        let fixture = try CatalogFixture()
        defer { fixture.remove() }
        let catalog = ThemeCatalog(directory: fixture.directory)
        let entry = try await catalog.install(PackService().read(from: fixture.source(tokens: ["fontDesign": token])))
        let rendered = RenderedAppearance()
        try await rendered.load(entry, catalog: catalog)
        #expect(rendered.fontDesign == design)
    }

    @Test(arguments: [true, false])
    func `Switching from a serif theme renders the original design`(toOmittedTheme: Bool) async throws {
        let fixture = try CatalogFixture()
        defer { fixture.remove() }
        let catalog = ThemeCatalog(directory: fixture.directory)
        let source = try fixture.source(tokens: ["fontDesign": "serif"])
        let custom = try await catalog.install(PackService().read(from: source))
        let next = try await toOmittedTheme ? catalog.install(PackService().read(from: fixture.source())) : nil
        let rendered = RenderedAppearance()
        try await rendered.load(custom, catalog: catalog)
        try await rendered.load(next, catalog: catalog)
        #expect(rendered.fontDesign == .default)
    }

    @Test func `Unreadable theme falls back to original`() async throws {
        let fixture = try CatalogFixture()
        defer { fixture.remove() }
        let catalog = ThemeCatalog(directory: fixture.directory)
        let source = try fixture.source(name: "Custom", tokens: [
            "colors": ["light": ["primary": ["srgb": "#FF0000"]]], "fontDesign": "serif"
        ])
        let entry = try await catalog.install(PackService().read(from: source))
        let rendered = RenderedAppearance()
        try await rendered.load(entry, catalog: catalog)
        #expect(rendered.palette != .original)
        #expect(rendered.fontDesign == .serif)
        try await catalog.remove(entry)
        await #expect(throws: ThemeCatalogError.changed) {
            try await rendered.load(entry, catalog: catalog)
        }
        #expect(rendered.palette == .original)
        #expect(rendered.fontDesign == .default)
    }

    @Test func `The trait separator resolves from the palette in the environment`() {
        let palette = Palette { _ in .srgb(red: 0x12, green: 0x34, blue: 0x56) }
        var environment = EnvironmentValues()
        environment.paletteTrait = RenderedPalette(Colors(light: palette, dark: palette))
        #expect(PaletteTrait.separator.resolve(in: environment).description == "#123456FF")
    }

    @Test(arguments: [(ColorScheme.light, false), (.dark, true)])
    func `A role is clear only in the appearance where its color is clear`(scheme: ColorScheme, isClear: Bool) {
        let light = Palette { $0 == .sidebar ? .srgb(red: 18, green: 18, blue: 18) : .system(.label) }
        let palette = RenderedPalette(Colors(light: light, dark: OriginalAppearance.palette))
        #expect(palette.isClear(.sidebar, scheme: scheme) == isClear)
    }

    @Test(arguments: [(Palette.Role.background, true), (.sidebar, false)])
    func `Images are equal only when their data is equal`(role: Palette.Role, isEqual: Bool) {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 3, height: 3)).pngData { _ in }
        let background = RenderedImages(Images(light: [.background: image], dark: [:]))
        #expect((background == RenderedImages(Images(light: [role: image], dark: [:]))) == isEqual)
    }

    @Test(arguments: [
        (Palette.Role.background, ColorScheme.light, true), (.background, .dark, false), (.sidebar, .light, false)
    ])
    func `A role has an image only in the appearance that provides one`(
        role: Palette.Role,
        scheme: ColorScheme,
        hasImage: Bool
    ) {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 3, height: 3)).pngData { _ in }
        let images = RenderedImages(Images(light: [.background: image], dark: [:]))
        #expect((images.image(role, scheme: scheme) != nil) == hasImage)
    }

    @Test(
        arguments: [
            (Palette.Role.background, UIUserInterfaceStyle.dark, UIUserInterfaceLevel.base, "#0D0C11FF"),
            (.background, .dark, .elevated, "#201F24FF"),
            (.background, .light, .elevated, "#0D0C11FF"),
            (.surface, .dark, .elevated, "#1C1C1EFF"),
            (.primary, .dark, .elevated, "#9945FFFF"),
        ]
    )
    func `Dark sheets lift sRGB layer colors`(
        role: Palette.Role,
        style: UIUserInterfaceStyle,
        level: UIUserInterfaceLevel,
        expected: String
    ) {
        let palette = Palette {
            switch $0 {
            case .background: .srgb(red: 0x0D, green: 0x0C, blue: 0x11)
            case .surface: .system(.systemGroupedBackground)
            default: .srgb(red: 0x99, green: 0x45, blue: 0xFF)
            }
        }
        let traits = UITraitCollection {
            $0.userInterfaceStyle = style
            $0.userInterfaceLevel = level
        }
        let resolved = UIColor(RenderedPalette(Colors(light: palette, dark: palette))[role]).resolvedColor(with: traits)
        #expect(SwiftUI.Color(uiColor: resolved).resolve(in: EnvironmentValues()).description == expected)
    }
}
