import SwiftUI
import Themes

/// Gives a split view's sidebar column the app's shared width, an inline title, and the theme's sidebar background.
private struct SidebarColumn: ViewModifier {
    func body(content: Content) -> some View {
        content
            .navigationSplitViewColumnWidth(min: 320, ideal: 360)
            .toolbarTitleDisplayMode(.inline)
            .themedBackground(.sidebar)
    }
}

extension View {
    /// Gives the sidebar column that contains this view the app's shared width, an inline title, and the theme's sidebar background.
    ///
    /// - Returns: The view as a sidebar column, with the system sidebar when the theme has no sidebar color or image.
    func sidebarColumn() -> some View {
        modifier(SidebarColumn())
    }
}
