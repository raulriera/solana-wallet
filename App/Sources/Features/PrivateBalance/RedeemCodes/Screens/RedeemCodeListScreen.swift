import Privacy
import RPC
import SwiftUI
import Transactions

/// Lists an account's open codes of an asset, newest first, links to each code's screen, and closes once none is
/// open.
struct RedeemCodeListScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PrivateBalanceStore.self) private var privateBalances
    /// Whether the list is the top screen.
    @State private var isShown = false
    let account: Account
    let network: Network
    /// The asset whose codes the list shows.
    let asset: PrivateAsset

    var body: some View {
        let codes = privateBalances.balance(for: account, on: network)?.codesByAsset[asset] ?? []
        List(codes) { code in
            NavigationLink(value: RedeemCodeRoute.code(index: code.record.index)) {
                RedeemCodeRow(amount: code.record.tokenAmount, asset: code.record.asset.displayAsset,
                              created: code.record.created)
            }
        }
        .animation(.default, value: codes)
        .navigationTitle("Cash Codes")
        .toolbarTitleDisplayMode(.inline)
        .onAppear {
            isShown = true
            closeIfEmpty(codes)
        }
        .onDisappear { isShown = false }
        .onChange(of: codes.isEmpty) { closeIfEmpty(codes) }
    }

    /// Closes the list while it's the top screen and has no open codes.
    ///
    /// - Parameter codes: The open codes.
    private func closeIfEmpty(_ codes: [OutstandingRedeemCode]) {
        if isShown, codes.isEmpty { dismiss() }
    }
}
