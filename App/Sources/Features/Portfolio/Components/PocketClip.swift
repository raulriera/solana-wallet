import SwiftUI

/// A shape that covers everything above a pocket's lip.
nonisolated struct PocketClip: Shape {
    func path(in rect: CGRect) -> Path {
        let overhang: CGFloat = 32
        var path = PocketLip().path(in: rect)
        path.addLine(to: CGPoint(x: rect.maxX + overhang, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX + overhang, y: rect.minY - overhang))
        path.addLine(to: CGPoint(x: rect.minX - overhang, y: rect.minY - overhang))
        path.addLine(to: CGPoint(x: rect.minX - overhang, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
