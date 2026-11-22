import SwiftUI
import Transactions

/// A row that shows an open code's amount and when it was created.
struct RedeemCodeRow: View {
    let code: OutstandingRedeemCode
    /// The asset that the code holds.
    let asset: Asset

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(TokenAmount(lamports: code.record.amount), format: .amount(of: asset))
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
