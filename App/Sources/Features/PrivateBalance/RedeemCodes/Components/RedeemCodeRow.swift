import Privacy
import SwiftUI
import Transactions

/// A row that shows an open code's amount and when it was created.
struct RedeemCodeRow: View {
    let code: OutstandingRedeemCode

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(code.record.tokenAmount, format: .amount(of: code.record.asset.displayAsset))
                Text(code.record.created, format: .relative(presentation: .named))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "qrcode")
        }
        .accessibilityElement(children: .combine)
    }
}
