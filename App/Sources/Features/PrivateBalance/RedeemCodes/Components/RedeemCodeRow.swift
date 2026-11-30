import Privacy
import SwiftUI
import Transactions

/// A row that shows an open code's amount and when it was created.
struct RedeemCodeRow: View {
    let record: RedeemCodeRecord

    var body: some View {
        Label {
            Text(record.tokenAmount, format: .amount(of: record.asset.displayAsset))
            Text(record.created, format: Date.RelativeFormatStyle(presentation: .named,
                                                                  capitalizationContext: .beginningOfSentence))
        } icon: {
            Image(systemName: "qrcode")
                .foregroundStyle(.primary)
        }
        .labelStyle(.subtitled)
        .accessibilityElement(children: .combine)
    }
}
