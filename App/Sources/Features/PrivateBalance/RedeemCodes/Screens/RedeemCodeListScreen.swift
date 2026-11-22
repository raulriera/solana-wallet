import RPC
import SwiftUI
import Transactions

/// Lists an account's open codes, newest first, links to each code's screen, and closes once none is open.
struct RedeemCodeListScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PrivateBalanceStore.self) private var privateBalances
    /// Whether the list is the top screen.
    @State private var isShown = false
    let account: Account
    let network: Network
    /// The asset that the codes hold.
    let asset: Asset

    var body: some View {
        let codes = (privateBalances.balance(for: account, on: network)?.codes ?? [])
            .sorted { $0.record.created > $1.record.created }
        List(codes, id: \.record.index) { code in
            NavigationLink(value: RedeemCodeRoute.code(index: code.record.index)) {
                RedeemCodeRow(code: code, asset: asset)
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
