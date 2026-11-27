import Privacy
import SwiftUI
import Transactions

/// A row that shows an open code's amount and when it was created.
struct RedeemCodeRow: View {
    let code: OutstandingRedeemCode

    var body: some View {
        Label {
            Text(code.record.tokenAmount, format: .amount(of: code.record.asset.displayAsset))
            Text(code.record.created, format: .relative(presentation: .named))
        } icon: {
            Image(systemName: "qrcode")
        }
        .labelStyle(.subtitled)
        .accessibilityElement(children: .combine)
    }
}
