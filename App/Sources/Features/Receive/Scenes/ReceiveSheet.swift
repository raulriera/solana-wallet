import RPC
import SwiftUI
import Transactions

/// Presents the receive screen, and the redeem of a Cash Code that it pushes, in its own navigation stack.
struct ReceiveSheet: View {
    @Environment(\.dismiss) private var dismiss
    let account: Account
    let network: Network

    var body: some View {
        NavigationStack {
            ReceiveScreen(account: account, network: network)
                .cancellationAction()
        }
        .limitedTextSize()
        .environment(\.dismissParentContainer, dismiss)
    }
}
