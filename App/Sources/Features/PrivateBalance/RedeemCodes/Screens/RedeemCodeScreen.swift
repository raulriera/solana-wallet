import CryptoKit
import Foundation
import RPC
import SwiftUI
import Transactions

/// Shows an open code as a QR code and as text, with ways to share and copy it.
struct RedeemCodeScreen: View {
    @Environment(\.palette) private var palette
    let code: OutstandingRedeemCode
    /// The asset that the code holds.
    let asset: Asset

    var body: some View {
        let text = code.code.text
        Form {
            Section {
                QRCode(text: text)
                    .listRowBackground(Color.clear)
            } footer: {
                Text("Created \(code.record.created, format: .relative(presentation: .named)).",
                     comment: "Footer under a Cash Code's QR code. The variable is when the code was created, such as 2 days ago.")
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(palette.secondaryText)
            }

            Section("Code") {
                FullAddress(text: text)
                Group {
                    ShareLink(item: text)
                    CopyButton(text: text)
                }
                .foregroundStyle(palette.primary)
            }
        }
        .navigationTitle(Text(TokenAmount(lamports: code.record.amount), format: .amount(of: asset)))
        .toolbarTitleDisplayMode(.inline)
    }
}

#Preview {
    if let code = try? RedeemCode(secret: SymmetricKey(data: Data(repeating: 7, count: 32)), network: .devnet) {
        let record = RedeemCodeRecord(index: 1, amount: 500_000_000, reserve: 1_341_176,
                                      created: .now.addingTimeInterval(-2 * 24 * 60 * 60), fundingSignature: "funding")
        NavigationStack {
            RedeemCodeScreen(code: OutstandingRedeemCode(record: record, code: code), asset: .nativeSOL)
        }
    }
}
