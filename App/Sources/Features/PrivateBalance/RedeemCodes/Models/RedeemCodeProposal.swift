import Privacy
import RPC
import Transactions

/// A proposed redeem or take-back of a redeem code.
struct RedeemCodeProposal: TransactionProposal {
    /// The code whose amount moves into the account's private balance.
    nonisolated enum Source: Equatable, Sendable {
        /// A code that someone sent, which the account redeems.
        case code(RedeemCode)
        /// The account's own code at an index, which the account takes back.
        case ownCode(index: UInt32)
    }

    /// What the review shows: what moves into the private balance after the fees that the code pays.
    nonisolated struct Review: Equatable, Sendable {
        /// The code's asset.
        let asset: PrivateAsset
        /// The amount of the code's asset that reaches the private balance, in its smallest unit.
        let amount: UInt64
        /// The SOL that a token code also returns, in lamports.
        let leftoverLamports: UInt64
        /// Whether the transaction also turns private balances on for the account.
        let turnsOn: Bool
    }

    typealias Error = PrivateBalanceError

    let source: Source
    let balances: any PrivateBalancing

    var refreshInterval: Duration { .seconds(30) }

    /// A redeem of a code that someone sent needs no approval: the code's own key signs and pays for it. It needs
    /// approval when it also turns private balances on, which the account signs.
    func needsApproval(of review: Review?) -> Bool {
        switch source {
        case .code: review?.turnsOn == true
        case .ownCode: true
        }
    }

    /// Prepares the transaction, turning private balances on first for a redeem into an account that has them off.
    ///
    /// - Parameters:
    ///   - account: The account whose private balance changes.
    ///   - network: The network to run on.
    /// - Returns: The prepared transaction.
    /// - Throws: ``PrivateBalanceError/turnedOff`` when the person cancels turning private balances on, or the error of
    ///   turning them on or of preparing the transaction.
    func prepare(from account: Account, on network: Network) async throws -> PreparedPrivateTransaction {
        switch source {
        case .code(let code):
            do {
                return try await balances.prepare(.redeem(code), from: account, on: network)
            } catch PrivateBalanceError.turnedOff {
                do {
                    try await balances.enable(account, on: network)
                } catch is CancellationError where !Task.isCancelled {
                    throw PrivateBalanceError.turnedOff
                }
                return try await balances.prepare(.redeem(code), from: account, on: network)
            }
        case .ownCode(let index):
            return try await balances.prepare(.takeBack(index: index), from: account, on: network)
        }
    }

    func simulate(
        _ preparation: PreparedPrivateTransaction,
        with coordinator: any TransactionCoordinating,
        from account: Account
    ) async throws -> ProposedTransaction<Review> {
        let (simulation, transaction) = try await coordinator.simulate(preparation)
        _ = try simulation.checkedNetworkFee(lackingFunds: .codeUnderfunded)
        guard case .redeem(let redemption) = transaction.effect else { throw PrivateBalanceError.preparationFailed }
        let review = Review(asset: redemption.asset, amount: redemption.received.amount,
                            leftoverLamports: redemption.received.leftoverLamports, turnsOn: preparation.registers)
        return ProposedTransaction(
            simulation: simulation,
            review: review,
            kind: .codeRedemption,
            settling: PrivateBalanceSettlement(balances: balances, transaction: transaction)
        )
    }
}
