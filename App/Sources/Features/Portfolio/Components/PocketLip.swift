import SwiftUI

/// A pocket's lip: a line along the bottom edge, from the leading to the trailing side, that dips at its center.
nonisolated struct PocketLip: Shape {
    func path(in rect: CGRect) -> Path {
        let depth: CGFloat = 18
        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.width * 0.32, y: rect.maxY))
            path.addCurve(
                to: CGPoint(x: rect.midX, y: rect.maxY + depth),
                control1: CGPoint(x: rect.width * 0.42, y: rect.maxY),
                control2: CGPoint(x: rect.width * 0.42, y: rect.maxY + depth)
            )
            path.addCurve(
                to: CGPoint(x: rect.width * 0.68, y: rect.maxY),
                control1: CGPoint(x: rect.width * 0.58, y: rect.maxY + depth),
                control2: CGPoint(x: rect.width * 0.58, y: rect.maxY)
            )
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        }
    }
}
