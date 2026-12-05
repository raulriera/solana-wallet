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

    @Test(
        arguments: [
            (OriginalAppearance.palette, ColorScheme.light, SwiftUI.Color(uiColor: .separator)),
            (OriginalAppearance.palette, .dark, SwiftUI.Color(uiColor: .separator)),
            (
                Palette { _ in .srgb(red: 0x12, green: 0x34, blue: 0x56) },
                .light,
                SwiftUI.Color(red: 0x12 / 255, green: 0x34 / 255, blue: 0x56 / 255)
            ),
        ]
    )
    func `Trait colors resolve from the palette in the environment`(
        palette: Palette,
        scheme: ColorScheme,
        separator: SwiftUI.Color
    ) {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        environment.paletteTrait = RenderedPalette(Colors(light: palette, dark: palette))
        let resolved = PaletteTrait.color(.separator).resolve(in: environment)
        #expect(resolved.description == separator.resolve(in: environment).description)
    }

    @Test(arguments: [(ColorScheme.light, true), (.dark, false)])
    func `Only a clear sidebar color keeps the system sidebar`(scheme: ColorScheme, replacesSidebar: Bool) {
        let light = Palette { $0 == .sidebar ? .srgb(red: 18, green: 18, blue: 18) : .system(.label) }
        let palette = RenderedPalette(Colors(light: light, dark: OriginalAppearance.palette))
        #expect((palette.sidebar(scheme: scheme) != nil) == replacesSidebar)
    }

    @Test(
        arguments: [
            (Palette.Role.background, UIUserInterfaceStyle.dark, UIUserInterfaceLevel.base, "#0D0C11FF"),
            (.background, .dark, .elevated, "#201F24FF"),
            (.separator, .dark, .elevated, "#3F3B48FF"),
            (.background, .light, .elevated, "#F3EFFBFF"),
            (.primary, .dark, .elevated, "#9945FFFF"),
        ]
    )
    func `Dark sheets lift sRGB layer colors`(
        role: Palette.Role,
        style: UIUserInterfaceStyle,
        level: UIUserInterfaceLevel,
        expected: String
    ) {
        let dark = Palette { role in
            switch role {
            case .background: .srgb(red: 0x0D, green: 0x0C, blue: 0x11)
            case .separator: .srgb(red: 0x2E, green: 0x2A, blue: 0x38)
            default: .srgb(red: 0x99, green: 0x45, blue: 0xFF)
            }
        }
        let light = Palette { _ in .srgb(red: 0xF3, green: 0xEF, blue: 0xFB) }
        let traits = UITraitCollection {
            $0.userInterfaceStyle = style
            $0.userInterfaceLevel = level
        }
        let resolved = UIColor(RenderedPalette(Colors(light: light, dark: dark))[role]).resolvedColor(with: traits)
        #expect(SwiftUI.Color(uiColor: resolved).resolve(in: EnvironmentValues()).description == expected)
    }
}
