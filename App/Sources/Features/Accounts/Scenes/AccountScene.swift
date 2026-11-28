import SwiftUI

/// Shows the screen of one saved account, which renames it.
struct AccountScene: View {
    @State private var rename = AccountRenameModel()
    @State private var deletion = AccountDeletionModel()
    /// The account to show.
    let account: Account

    var body: some View {
        NavigationStack {
            AccountScreen(account: account, canDelete: false, rename: rename, deletion: deletion)
                .accountRenameLifecycle()
        }
    }
}
