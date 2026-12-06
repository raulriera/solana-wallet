import SwiftUI

/// Loads a window's theme and applies it and the token layout to the window's views.
private struct WindowAppearance: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @State private var rendered = RenderedAppearance()
    @State private var error: ThemeError?
    let services: AppearanceServices

    private var selectedTheme: ThemeEntry? { services.appearance.snapshot?.theme }

    func body(content: Content) -> some View {
        content
            .alert(error: $error)
            .environment(\.palette, rendered.palette)
            .environment(\.images, rendered.images)
            .environment(\.cardStyle.layout, services.appearance.preferences.tokenLayout)
            .tint(rendered.palette.primary)
            .fontDesign(rendered.fontDesign)
            .formStyle(.themed)
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                do { try await services.appearance.activate() }
                catch { report(error, as: .settingsUnreadable) }
            }
            .task(id: selectedTheme?.revision) { await loadSelectedTheme() }
    }

    /// Loads the selected theme.
    private func loadSelectedTheme() async {
        let theme = selectedTheme
        do { try await rendered.load(theme, catalog: services.catalog) }
        catch {
            report(error, as: .themeUnreadable)
            if let theme, !Task.isCancelled { try? await services.appearance.forget(theme.id) }
        }
    }

    /// Shows an error unless the task is cancelled.
    ///
    /// - Parameters:
    ///   - error: The error that occurred.
    ///   - themeError: The error to show.
    private func report(_ error: any Error, as themeError: ThemeError) {
        guard !Task.isCancelled, !(error is CancellationError) else { return }
        self.error = themeError
    }
}

extension View {
    /// Loads a window's theme and applies it and the token layout to this view's hierarchy.
    ///
    /// - Parameter services: The shared appearance services.
    /// - Returns: A view in the window's theme and token layout.
    func windowAppearance(services: AppearanceServices) -> some View {
        modifier(WindowAppearance(services: services))
    }
}
