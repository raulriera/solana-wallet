import SwiftUI

/// Floods the screen with the primary color from the takeover's source, shows a large symbol over an amount and a
/// title, then shrinks into the takeover's target, where the symbol lands on the matching symbol of the content.
private struct Takeover: ViewModifier {
    @Environment(TakeoverAnchors.self) private var anchors
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var symbolSize = 130
    @ScaledMetric(relativeTo: .largeTitle) private var amountSize = 56
    @State private var phase = Phase.idle
    @State private var frame = CGRect.zero
    @State private var slot = CGRect.zero
    let isPresented: Bool
    let systemImage: String
    let title: LocalizedStringResource
    let amount: String

    func body(content: Content) -> some View {
        let isActive = phase != .idle && phase != .done
        let isLanding = phase == .landing
        let diameter = 2 * (frame.width + frame.height)
        let floodScale = switch phase {
        case .idle, .seed, .done: 0.001
        case .flood, .message: 1.0
        case .landing: anchors.target.width * 0.8 / diameter
        }
        content
            .opacity(phase == .seed || phase == .flood ? 0 : 1)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
            .overlay {
                if isActive {
                    ZStack {
                        Circle()
                            .fill(palette.primary)
                            .frame(width: diameter, height: diameter)
                            .scaleEffect(floodScale)
                            .position(local(isLanding ? anchors.target : anchors.source))

                        VStack(spacing: 12) {
                            Color.clear
                                .frame(width: symbolSize, height: symbolSize)
                                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { slot = $0 }
                            Text(phase == .message ? amount : "")
                                .font(.system(size: amountSize, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                            Text(title)
                                .font(.title2.weight(.semibold))
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(palette.onPrimary)
                        .padding(.horizontal)
                        .opacity(phase == .message ? 1 : 0)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .ignoresSafeArea(edges: .vertical)

                        if phase == .message || isLanding {
                            Image(systemName: systemImage)
                                .font(.largeTitle)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(isLanding ? palette.surface : palette.onPrimary, palette.primary)
                                .drawOnAppear()
                                .scaleEffect(isLanding ? 1 : slot.width / max(anchors.target.width, 1))
                                .position(local(isLanding ? anchors.target : slot))
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
            .toolbar {
                if isActive {
                    ToolbarItem(placement: .title) {
                        Color.clear
                    }
                }
            }
            .task(id: isPresented) { await play() }
    }

    /// Returns the center of a global frame in the content's coordinates.
    ///
    /// - Parameter global: A frame in global coordinates.
    /// - Returns: The frame's center, relative to the content's origin.
    private func local(_ global: CGRect) -> CGPoint {
        CGPoint(x: global.midX - frame.minX, y: global.midY - frame.minY)
    }

    /// Plays the takeover once, the first time it's presented, unless Reduce Motion is on.
    private func play() async {
        guard isPresented, phase == .idle, !reduceMotion else { return }
        phase = .seed
        do {
            try await Task.sleep(for: .milliseconds(30))
            withAnimation(.smooth(duration: 0.55)) { phase = .flood }
            try await Task.sleep(for: .seconds(0.55))
            withAnimation(.smooth(duration: 0.5)) { phase = .message }
            try await Task.sleep(for: .seconds(1.8))
            withAnimation(.snappy(duration: 0.55)) { phase = .landing } completion: { phase = .done }
        } catch {
            phase = .done
        }
    }

    /// The takeover's steps, in order.
    private enum Phase {
        case idle, seed, flood, message, landing, done
    }
}

extension View {
    /// Celebrates this content's arrival: floods the screen from the environment's takeover source, shows a large
    /// symbol over an amount and a title, then shrinks into the takeover target, which shows the same symbol.
    ///
    /// Plays once, the first time `isPresented` is true, and not when Reduce Motion is on. The target is a Large Title
    /// symbol in the content, marked with `takeoverAnchor(\.target)` on a form row.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the takeover plays.
    ///   - systemImage: The SF Symbol that the takeover shows and that the target shows.
    ///   - title: The title under the amount.
    ///   - amount: The formatted amount, which rolls in.
    /// - Returns: The content with the takeover over it.
    func takeover(isPresented: Bool, systemImage: String, title: LocalizedStringResource, amount: String) -> some View {
        modifier(Takeover(isPresented: isPresented, systemImage: systemImage, title: title, amount: amount))
    }
}
