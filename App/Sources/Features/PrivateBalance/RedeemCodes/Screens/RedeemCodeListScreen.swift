import RPC
import SwiftUI
import Transactions

/// Lists an account's open codes, newest first, and pushes each code's screen.
struct RedeemCodeListScreen: View {
    @Environment(PrivateBalanceStore.self) private var privateBalances
    let account: Account
    let network: Network
    /// The asset that the codes hold.
    let asset: Asset

    var body: some View {
        let codes = (privateBalances.balance(for: account, on: network)?.codes ?? [])
            .sorted { $0.record.created > $1.record.created }
        List(codes, id: \.record.index) { code in
            NavigationLink {
                RedeemCodeScreen(code: code, asset: asset)
            } label: {
                RedeemCodeRow(code: code, asset: asset)
            }
        }
        .animation(.default, value: codes)
        .navigationTitle("Cash Codes")
        .toolbarTitleDisplayMode(.inline)
    }
}
