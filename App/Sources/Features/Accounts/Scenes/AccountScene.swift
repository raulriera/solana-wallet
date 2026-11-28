import SwiftUI

/// Shows the screen of one saved account, which renames it.
struct AccountScene: View {
    @Environment(AccountStore.self) private var store
    @State private var rename = AccountRenameModel()
    @State private var deletion = AccountDeletionModel()
    /// The identifier of the account to show.
    let id: Account.ID

    var body: some View {
        NavigationStack {
            if let account = store.accounts.first(where: { $0.id == id }) {
                AccountScreen(account: account, canDelete: false, rename: rename, deletion: deletion)
                    .accountRenameLifecycle()
            }
        }
    }
}
