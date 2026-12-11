import SwiftUI

/// The amount and title that a takeover shows centered over its flood, under the space where its symbol shows.
struct TakeoverMessage: View {
    @Environment(\.palette) private var palette
    @ScaledMetric(relativeTo: .largeTitle) private var symbolSize = 130
    @ScaledMetric(relativeTo: .largeTitle) private var amountSize = 56
    let amount: String
    let title: LocalizedStringResource
    let isShown: Bool
    /// The global frame of the space above the amount, where the takeover's symbol shows.
    @Binding var slot: CGRect

    var body: some View {
        VStack(spacing: 12) {
            Color.clear
                .frame(width: symbolSize, height: symbolSize)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { slot = $0 }
            Text(isShown ? amount : "")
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
        .opacity(isShown ? 1 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(edges: .vertical)
    }
}
