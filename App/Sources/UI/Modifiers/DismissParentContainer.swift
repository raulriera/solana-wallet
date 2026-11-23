import SwiftUI

/// Gives the screens inside a container, such as a sheet's navigation stack, the action that dismisses the container.
private struct DismissParentContainer: ViewModifier {
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .environment(\.dismissParentContainer, dismiss)
    }
}

extension View {
    /// Gives the screens inside a container, such as a sheet's navigation stack, the action that dismisses the
    /// container.
    ///
    /// - Returns: The container, whose screens can dismiss it.
    func dismissParentContainer() -> some View {
        modifier(DismissParentContainer())
    }
}
