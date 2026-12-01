import SwiftUI
import Transactions

/// Lists the addresses an account can pay, with a row for a new payment's unlisted address, below any sections of
/// its own, and says so when there's no address to list.
struct RecipientList<Leading: View>: View {
    @Binding var selection: Address?
    /// The contact whose deletion waits for confirmation.
    @State private var removal: Contact?
    let lists: ContactLists
    let leading: Leading

    /// Creates a list of the addresses an account can pay.
    ///
    /// - Parameters:
    ///   - selection: The address to pay.
    ///   - lists: The addresses the account can pay.
    ///   - leading: The sections above the addresses.
    init(selection: Binding<Address?>, lists: ContactLists, @ViewBuilder leading: () -> Leading) {
        _selection = selection
        self.lists = lists
        self.leading = leading()
    }

    var body: some View {
        List(selection: $selection) {
            leading

            if let newPayment = selection, !lists.lists(newPayment) {
                Section("New Payment") {
                    RecipientRow(recipient: PaymentRecipient(address: newPayment, name: nil))
                        .tag(newPayment)
                }
            }

            if !lists.accounts.isEmpty {
                Section("My Accounts") {
                    ForEach(lists.accounts) { account in
                        RecipientRow(recipient: account.recipient)
                            .tag(account.address)
                            .swipeActions(edge: .leading) {
                                FavoriteButton(contact: account)
                                    .swipeActionTint(.yellow)
                            }
                    }
                }
            }

            if !lists.favorites.isEmpty {
                Section("Favorites") {
                    ForEach(lists.favorites) { favorite in
                        RecipientRow(recipient: favorite.recipient)
                            .tag(favorite.address)
                            .swipeActions(edge: .leading) {
                                FavoriteButton(contact: favorite)
                                    .swipeActionTint(.yellow)
                            }
                    }
                }
            }

            if !lists.contacts.isEmpty {
                Section("Contacts") {
                    ForEach(lists.contacts) { contact in
                        RecipientRow(recipient: contact.recipient)
                            .tag(contact.address)
                            .swipeActions(edge: .leading) {
                                FavoriteButton(contact: contact)
                                    .swipeActionTint(.yellow)
                            }
                            .swipeDelete(contact, removal: $removal)
                            .contactDeletion(of: contact, removal: $removal)
                    }
                }
            }

            if !lists.recents.isEmpty {
                Section("Recents") {
                    ForEach(lists.recents) { payment in
                        RecipientRow(recipient: PaymentRecipient(address: payment.address, name: nil),
                                     date: payment.date)
                            .tag(payment.address)
                            .swipeActions(edge: .leading) {
                                AddContactButton(address: payment.address)
                                    .swipeActionTint(.blue)
                            }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .overlay {
            if lists.isLoaded, lists.isEmpty, selection == nil {
                Text("No Contacts")
                    .foregroundStyle(.secondary)
            }
        }
        .animation(.default, value: lists.isLoaded)
    }
}

extension RecipientList where Leading == EmptyView {
    /// Creates a list of only the addresses an account can pay.
    ///
    /// - Parameters:
    ///   - selection: The address to pay.
    ///   - lists: The addresses the account can pay.
    init(selection: Binding<Address?>, lists: ContactLists) {
        self.init(selection: selection, lists: lists) {}
    }
}
