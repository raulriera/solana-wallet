import SwiftUI

/// Adds a cancel or close button at the leading edge of a presented screen's top toolbar, which dismisses the screen's
/// container, or the screen when there's no container.
private struct CancellationAction: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dismissParentContainer) private var dismissParentContainer
    let role: ButtonRole
    let isHidden: Bool

    func body(content: Content) -> some View {
        content
            .toolbar {
                if !isHidden {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: role) { (dismissParentContainer ?? dismiss)() }
                            .tint(.primary)
                    }
                }
            }
    }
}

extension View {
    /// Adds a cancel or close button at the leading edge of a presented screen's top toolbar, which dismisses the
    /// screen's container, or the screen when there's no container.
    ///
    /// - Parameters:
    ///   - role: `cancel` for a screen that takes input, or `close` for a screen with nothing to discard.
    ///   - isHidden: Whether the button is hidden.
    /// - Returns: The view with the button.
    func cancellationAction(role: ButtonRole = .cancel, isHidden: Bool = false) -> some View {
        modifier(CancellationAction(role: role, isHidden: isHidden))
    }
}
