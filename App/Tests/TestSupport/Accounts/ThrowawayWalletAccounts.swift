import Foundation
import SwiftUI
import Testing
import Wallet
@testable import Pubkey

@MainActor
struct ThrowawayWalletAccounts {
    let first: Pubkey.Account
    let storage: StoredValue<[Pubkey.Account]>
    let store: AccountStore
    let recovery: SecurityRecoveryStore
    let creation: AccountCreation
    let transactions = TransactionStore.unused

    init(readError: (any Error)? = nil) async throws {
        let recoveryID = UUID()
        first = try await ThrowawayWallet.account(recoveryID: recoveryID)
        storage = StoredValue([first])
        store = AccountStore.inMemory(storage)
        await store.load()
        recovery = SecurityRecoveryStore(records: [recoveryID: try ThrowawayWallet.recovery()], readError: readError)
        creation = AccountCreation(recovery: recovery, wallet: Wallet())
    }

    func hosted(_ content: some View) throws -> HostedWindow<some View> {
        try HostedWindow(content.environment(self))
    }
}

extension View {
    func environment(_ wallet: ThrowawayWalletAccounts) -> some View {
        environment(wallet.store).environment(\.accountCreation, wallet.creation).environment(wallet.transactions)
    }
}
