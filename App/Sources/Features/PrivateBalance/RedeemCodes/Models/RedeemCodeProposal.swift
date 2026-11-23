import Privacy
import RPC
import Transactions

/// A proposed redeem or take-back of a redeem code.
struct RedeemCodeProposal: TransactionProposal {
    /// What the transaction does with a code.
    nonisolated enum Action: Equatable, Sendable {
        /// Moves a code's SOL into the account's private balance.
        case redeem(RedeemCode)
        /// Moves the account's own code at an index back into its private balance.
        case takeBack(index: UInt32)
    }

    /// What the review shows about the transaction.
    nonisolated enum Review: Equatable, Sendable {
        /// What a redeem or take-back moves into the private balance after the fees that the code pays: an amount of
        /// the code's asset in its smallest unit, the leftover SOL that a token code also returns in lamports, and
        /// whether the transaction also turns private balances on for the account.
        case redemption(PrivateAsset, amount: UInt64, leftoverLamports: UInt64, turnsOn: Bool)
    }

    typealias Error = PrivateBalanceError

    let action: Action
    let balances: any PrivateBalancing

    var refreshInterval: Duration { .seconds(30) }

    /// Prepares the transaction of the action, turning private balances on first for a redeem into an account that has
    /// them off.
    ///
    /// - Parameters:
    ///   - account: The account whose private balance changes.
    ///   - network: The network to run on.
    /// - Returns: The prepared transaction.
    /// - Throws: ``PrivateBalanceError/turnedOff`` when the person cancels turning private balances on, or the error of
    ///   turning them on or of preparing the transaction.
    func prepare(from account: Account, on network: Network) async throws -> PreparedPrivateTransaction {
        switch action {
        case .redeem(let code):
            return try await balances.prepareTurningOn(.redeem(code), from: account, on: network)
        case .takeBack(let index):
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
        let review = Review.redemption(redemption.asset, amount: redemption.received.amount,
                                       leftoverLamports: redemption.received.leftoverLamports,
                                       turnsOn: preparation.registers)
        return ProposedTransaction(
            simulation: simulation,
            review: review,
            kind: .codeRedemption,
            settling: PrivateBalanceSettlement(balances: balances, transaction: transaction)
        )
    }
}
