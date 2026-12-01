import RPC
import SwiftUI
import Transactions
import Wallet

/// Shows an account's address as a QR code and as text, with a way to share it, and links to redeeming a Cash Code
/// where private balances work.
struct ReceiveScreen: View {
    @Environment(PrivateBalanceStore.self) private var privateBalances
    let account: Account
    let network: Network

    var body: some View {
        let address = account.address
        let status = privateBalances.balance(for: account, on: network)?.status
        let canRedeem = status != nil && status != .unavailable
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

            if canRedeem {
                Section {
                    NavigationLink("Redeem Cash Code", value: ReceiveRoute.redeemCode)
                        .lineLimit(1)
                }
            }
        }
        .animation(.default, value: canRedeem)
        .navigationDestination(for: ReceiveRoute.self) { _ in
            RedeemCodeEntryScreen(account: account, network: network)
        }
        .navigationTitle("Receive")
        .toolbarTitleDisplayMode(.inline)
    }
}
