import Portfolio
import RPC
import SwiftUI
import Transactions

/// Presents the choice of who to send a private balance to, or of a Cash Code of SOL instead, and pushes the keypad of
/// the send.
struct PrivateSendSheet: View {
    @Environment(ContactStore.self) private var store
    @Environment(AccountStore.self) private var accounts
    @Environment(RecentPaymentStore.self) private var recents
    @Environment(PrivateBalanceStore.self) private var privateBalances
    /// The account's public holding of the asset that's sent.
    let holding: Holding
    /// The account that sends.
    let account: Account
    let network: Network
    @State private var contacts = ContactsModel()
    /// The chosen recipient's address, or `nil` when none is chosen.
    @State private var selection: Address?
    /// The send to the chosen recipient, or `nil` when none is chosen.
    @State private var move: PrivateAmount<BalanceMoveProposal.Direction>?
    /// The new Cash Code being typed, or `nil` when none is.
    @State private var code: PrivateAmount<NewRedeemCodePurpose>?
    /// The recipient sheet's model, or `nil` when the sheet is closed.
    @State private var entry: RecipientEntryModel?

    var body: some View {
        let lists = contacts.lists(for: account, on: network, in: accounts.accounts,
                                   store: store, recents: recents)
        let offersCode = holding.id == .nativeSOL
            && privateBalances.canCreateCode(of: holding, for: account, on: network)
        NavigationStack {
            ContactsContainer(selection: $selection, lists: lists, contacts: contacts, entry: $entry,
                              showsEmptyList: offersCode) {
                RecipientList(selection: $selection, lists: lists) {
                    if offersCode {
                        Section {
                            Button("Send with a Cash Code", systemImage: "qrcode") {
                                code = privateBalances.newCode(of: holding, for: account, on: network)
                            }
                            .foregroundStyle(.tint)
                            .lineLimit(1)
                        } footer: {
                            Text("No address needed.",
                                 comment: "Footer under the button that pays with a Cash Code instead of an address.")
                        }
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        NewPaymentButton(entry: $entry)
                    }
                }
            }
            .navigationTitle("Send Privately")
            .toolbarTitleDisplayMode(.inline)
            .cancellationAction()
            .navigationDestination(item: $move) { move in
                PrivateAmountScreen<BalanceMoveProposal.Direction, BalanceMoveReviewScreen, BalanceMoveResultScreen>(
                    amount: move
                )
            }
            .navigationDestination(item: $code) { code in
                PrivateAmountScreen<NewRedeemCodePurpose, NewRedeemCodeReviewScreen, NewRedeemCodeResultScreen>(
                    amount: code
                )
            }
            .onChange(of: selection) { _, address in
                move = address.flatMap {
                    privateBalances.move(.send(to: lists.recipient(for: $0), in: lists.recipientContext), of: holding,
                                         for: account, on: network)
                }
                if move == nil { selection = nil }
            }
            .onChange(of: move?.id) { _, id in
                if id == nil { selection = nil }
            }
        }
        .limitedTextSize()
        .dismissParentContainer()
    }
}
