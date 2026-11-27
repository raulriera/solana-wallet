import Privacy
import Testing
@testable import RPC
@testable import widgets

actor CodeChangeBalances: PrivateBalancing {
    private var codeReads: [[OutstandingRedeemCode]]
    private let changes: AsyncThrowingStream<UInt64, any Error>
    private(set) var codeReadCount = 0

    init(codeReads: [[OutstandingRedeemCode]], changes: AsyncThrowingStream<UInt64, any Error>) {
        self.codeReads = codeReads
        self.changes = changes
    }

    func refresh(_ account: widgets.Account, on network: Network) async throws -> PrivateBalanceStatus {
        .balance(available: 0, pending: 0, of: .nativeSOL)
    }

    func outstandingCodes(of account: widgets.Account, on network: Network) async throws -> [OutstandingRedeemCode] {
        codeReadCount += 1
        return codeReads.count > 1 ? codeReads.removeFirst() : codeReads[0]
    }

    func codeChanges(of account: widgets.Account, on network: Network) async throws
        -> AsyncThrowingStream<UInt64, any Error> {
        changes
    }

    func enable(_ account: widgets.Account, on network: Network) async throws {
        Issue.record("Watching codes must not turn on private balances.")
    }

    func savedStatus(of account: widgets.Account, on network: Network) async throws -> PrivateBalanceStatus? {
        Issue.record("Watching codes must not read saved private balances.")
        return nil
    }

    func prepare(_ request: PrivateTransactionRequest, from account: widgets.Account, on network: Network) async throws
        -> PreparedPrivateTransaction {
        Issue.record("Watching codes must not prepare private transactions.")
        throw CancellationError()
    }

    func complete(_ transaction: PreparedPrivateTransaction, with outcome: TransactionOutcome) async throws
        -> PrivateBalanceStatus {
        Issue.record("Watching codes must not record private transactions.")
        return .off(isRegistered: false)
    }

    func removeAll() async throws {
        Issue.record("Watching codes must not delete private balances.")
    }
}
