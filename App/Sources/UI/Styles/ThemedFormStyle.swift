import SwiftUI

/// A grouped form style that draws a form in the theme's colors and background at a readable width, with a text guard
/// behind each section's header and footer.
struct ThemedFormStyle: FormStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        Form {
            ForEach(sections: configuration.content) { section in
                Section {
                    section.content
                        .listRowBackground(palette.surface)
                        .listRowSeparatorTint(PaletteTrait.separator)
                } header: {
                    section.header.textGuard()
                } footer: {
                    section.footer.textGuard()
                }
            }
        }
        .formStyle(.grouped)
        .readableContentWidth()
        .themedBackground()
        .environment(\.paletteTrait, palette)
    }
}

extension FormStyle where Self == ThemedFormStyle {
    /// A grouped form style in the theme's colors at a readable width.
    static var themed: Self { Self() }
}
