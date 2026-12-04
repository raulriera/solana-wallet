import Privacy
import Testing
@testable import RPC
@testable import Pubkey

actor CodeChangeBalances: PrivateBalancing {
    private let status: PrivateBalanceStatus
    private var codeReads: [[OutstandingRedeemCode]]
    private let changes: AsyncThrowingStream<UInt64, any Error>
    private var codeReadError: (any Error)?
    private(set) var codeReadCount = 0

    init(status: PrivateBalanceStatus, codeReads: [[OutstandingRedeemCode]],
         changes: AsyncThrowingStream<UInt64, any Error>, codeReadError: (any Error)? = nil) {
        self.status = status
        self.codeReads = codeReads
        self.changes = changes
        self.codeReadError = codeReadError
    }

    func failCodeReads(with error: any Error) {
        codeReadError = error
    }

    func refresh(_ account: Pubkey.Account, on network: Network) async throws -> PrivateBalanceStatus {
        status
    }

    func outstandingCodes(of account: Pubkey.Account, on network: Network) async throws -> [OutstandingRedeemCode] {
        codeReadCount += 1
        if let codeReadError { throw codeReadError }
        return codeReads.count > 1 ? codeReads.removeFirst() : codeReads[0]
    }

    func codeChanges(of account: Pubkey.Account, on network: Network) async throws
        -> AsyncThrowingStream<UInt64, any Error> {
        changes
    }

    func enable(_ account: Pubkey.Account, on network: Network) async throws {
        Issue.record("Watching codes must not turn on private balances.")
    }

    func savedStatus(of account: Pubkey.Account, on network: Network) async throws -> PrivateBalanceStatus? {
        Issue.record("Watching codes must not read saved private balances.")
        return nil
    }

    func prepare(_ request: PrivateTransactionRequest, from account: Pubkey.Account, on network: Network) async throws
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
