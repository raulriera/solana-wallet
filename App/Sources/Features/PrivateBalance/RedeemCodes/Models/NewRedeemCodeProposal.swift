import Privacy
import RPC
import Transactions

/// A proposed new redeem code: an amount of an asset that moves from one of the account's balances into the code.
struct NewRedeemCodeProposal: TransactionProposal {
    /// What the review shows about a new code.
    nonisolated struct Review: Equatable, Sendable {
        /// The new code, which shows once the transaction succeeds.
        let newCode: NewRedeemCode
        /// The network fee and the service tip, in lamports.
        let networkFee: UInt64
        /// The pool's fee, in lamports, or `nil` when there's none.
        let privacyFee: UInt64?
    }

    typealias Error = PrivateBalanceError

    /// The amount that the code holds, in the asset's smallest unit.
    let amount: UInt64
    let asset: PrivateAsset
    /// The balance that the amount leaves.
    let balance: PaymentModel.Balance
    let balances: any PrivateBalancing

    var refreshInterval: Duration { .seconds(30) }

    /// Prepares the code's transaction, turning private balances on first for a code from the public balance when the
    /// account has them off.
    ///
    /// - Parameters:
    ///   - account: The account that creates the code.
    ///   - network: The network to run on.
    /// - Returns: The prepared transaction.
    /// - Throws: ``PrivateBalanceError/turnedOff`` when the person cancels turning private balances on, or the error of
    ///   turning them on or of preparing the transaction.
    func prepare(from account: Account, on network: Network) async throws -> PreparedPrivateTransaction {
        let request = PrivateTransactionRequest.createCode(amount, of: asset, from: balance)
        switch balance {
        case .publicBalance: return try await balances.prepareTurningOn(request, from: account, on: network)
        case .privateBalance: return try await balances.prepare(request, from: account, on: network)
        }
    }

    func simulate(
        _ preparation: PreparedPrivateTransaction,
        with coordinator: any TransactionCoordinating,
        from account: Account
    ) async throws -> ProposedTransaction<Review> {
        let (simulation, transaction) = try await coordinator.simulate(preparation)
        let lackingFunds: PrivateBalanceError =
            switch balance {
            case .privateBalance: .insufficientPublicBalanceForFees
            case .publicBalance: .insufficientPublicBalance
            }
        let networkFee = try simulation.checkedNetworkFee(lackingFunds: lackingFunds)
        let (newCode, paid): (NewRedeemCode, UInt64) =
            switch transaction.effect {
            case .createCode(let new, _): (new, 0)
            case .depositCode(let new): (new, new.asset.lamports(moving: new.amount) + new.reserve)
            case .deposit, .mergedDeposit, .spend, .merge, .redeem: throw PrivateBalanceError.preparationFailed
            }
        let privacyFee = try simulation.otherFee(of: account.address, paying: paid, receiving: 0).nonZero
        return ProposedTransaction(
            simulation: simulation,
            review: Review(newCode: newCode, networkFee: networkFee, privacyFee: privacyFee),
            kind: .codeCreation,
            settling: PrivateBalanceSettlement(balances: balances, transaction: transaction)
        )
    }
}
