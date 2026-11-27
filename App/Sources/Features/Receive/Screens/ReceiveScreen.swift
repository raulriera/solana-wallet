import RPC
import SwiftUI
import Transactions
import Wallet

/// Shows an account's address as a QR code and as text, with a way to share it, and links to redeeming a Cash Code.
struct ReceiveScreen: View {
    let account: Account
    let network: Network

    var body: some View {
        let address = account.address
        Form {
            Section {
                QRCode(text: address.value)
                    .listRowBackground(Color.clear)
            } footer: {
                if network == .devnet {
                    Text("This address is on Devnet. Devnet tokens are for testing and have no monetary value.",
                         comment: "Footer under an account's QR code in a window on Devnet, Solana's test network.")
                }
            }

            Section("Address") {
                FullAddress(text: address.value)
                ShareLink(item: address.value)
                    .lineLimit(1)
            }

            Section {
                NavigationLink("Redeem Cash Code") {
                    RedeemCodeEntryScreen(account: account, network: network)
                }
            }
        }
        .navigationTitle("Receive")
        .toolbarTitleDisplayMode(.inline)
    }
}
