import SwiftUI

/// Where a takeover grows from and where its symbol lands, in global coordinates.
@Observable final class TakeoverAnchors {
    /// The frame of the control that the takeover grows from.
    var source = CGRect.zero
    /// The frame of the symbol that the takeover lands on.
    var target = CGRect.zero
}

/// Records a view's frame as one of the takeover's anchors.
private struct TakeoverAnchor: ViewModifier {
    @Environment(TakeoverAnchors.self) private var anchors
    let anchor: ReferenceWritableKeyPath<TakeoverAnchors, CGRect>

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                anchors[keyPath: anchor] = frame
            }
    }
}

extension View {
    /// Marks this view as the place a takeover grows from or lands on.
    ///
    /// - Parameter anchor: The anchor this view's frame sets, such as `\.source` or `\.target`.
    /// - Returns: The view, recording its frame in the environment's ``TakeoverAnchors``.
    func takeoverAnchor(_ anchor: ReferenceWritableKeyPath<TakeoverAnchors, CGRect>) -> some View {
        modifier(TakeoverAnchor(anchor: anchor))
    }
}
