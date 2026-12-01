import Privacy
import SwiftUI
import Transactions

/// A row that shows an open code's amount and when it was created.
struct RedeemCodeRow: View {
    let amount: TokenAmount
    let asset: Asset
    let created: Date

    var body: some View {
        Label {
            Text(amount, format: .amount(of: asset))
            Text(created, format: Date.RelativeFormatStyle(presentation: .named,
                                                                  capitalizationContext: .beginningOfSentence))
        } icon: {
            Image(systemName: "qrcode")
                .foregroundStyle(.primary)
        }
        .labelStyle(.subtitled)
        .accessibilityElement(children: .combine)
    }
}
