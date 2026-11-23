@testable import RPC
@testable import widgets

extension PrivateBalanceStore {
    static func fixture(_ responses: HTTPResponses, keys: StoredValue<PrivateBalances.Keys> = StoredValue(),
                        notes: StoredValue<PrivateBalances.Notes> = StoredValue(),
                        codes: StoredValue<PrivateBalances.Codes> = StoredValue(),
                        recovery: SecurityRecoveryStore? = nil,
                        transactions: TransactionStore = .unused, rpcStore: RPCStore = .inMemory(),
                        clock: any Clock<Duration> = ManualClock(),
                        provider: RPCSettings.Provider = .helius) throws -> PrivateBalanceStore {
        let balances = PrivateBalances.inMemory(keys: keys, notes: notes, codes: codes,
                                                recovery: try recovery ?? PrivateBalanceFixtures.recoveryStore(),
                                                responses: responses, provider: provider)
        return PrivateBalanceStore(balances: balances, transactions: transactions, rpcStore: rpcStore,
                                   clock: clock)
    }
}
