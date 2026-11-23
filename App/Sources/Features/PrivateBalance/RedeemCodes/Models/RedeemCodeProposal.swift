import Privacy
import RPC
import Transactions

/// A proposed creation, redeem, or take-back of a redeem code.
struct RedeemCodeProposal: TransactionProposal {
    /// What the transaction does with a code.
    nonisolated enum Action: Equatable, Sendable {
        /// Moves an amount of the account's asset, in its smallest unit, from one of its balances into a new code.
        case create(UInt64, of: PrivateAsset, from: PaymentModel.Balance)
        /// Moves a code's SOL into the account's private balance.
        case redeem(RedeemCode)
        /// Moves the account's own code at an index back into its private balance.
        case takeBack(index: UInt32)
    }

    /// What the review shows about the transaction.
    nonisolated enum Review: Equatable, Sendable {
        /// A new code at an index of the code root, which shows once the transaction succeeds, and its costs in
        /// lamports: the network fee, the pool's fee for the trees that the spend writes or `nil` when there's none,
        /// and the public SOL that the code holds to pay for redeeming it.
        case creation(index: UInt32, code: RedeemCode, networkFee: UInt64, privacyFee: UInt64?, redeemFees: UInt64)
        /// The SOL that a redeem or take-back moves into the private balance after the fees that the code pays, in
        /// lamports, and whether the transaction also turns private balances on for the account.
        case redemption(received: UInt64, turnsOn: Bool)
    }

    typealias Error = PrivateBalanceError

    let action: Action
    let balances: any PrivateBalancing

    var refreshInterval: Duration { .seconds(30) }

    /// Prepares the transaction of the action, turning private balances on first for a redeem or a new code from the
    /// public balance when the account has them off.
    ///
    /// - Parameters:
    ///   - account: The account whose private balance changes.
    ///   - network: The network to run on.
    /// - Returns: The prepared transaction.
    /// - Throws: ``PrivateBalanceError/preparationFailed`` for a new code of an asset other than SOL, which codes
    ///   don't hold; ``PrivateBalanceError/turnedOff`` when the person cancels turning private balances on; or the
    ///   error of turning them on or of preparing the transaction.
    func prepare(from account: Account, on network: Network) async throws -> PreparedPrivateTransaction {
        let request: PrivateTransactionRequest =
            switch action {
            case .create(let amount, .nativeSOL, .privateBalance): .createCode(amount)
            case .create(let amount, .nativeSOL, .publicBalance): .depositCode(amount)
            case .create: throw PrivateBalanceError.preparationFailed
            case .redeem(let code): .redeem(code)
            case .takeBack(let index): .takeBack(index: index)
            }
        do {
            return try await balances.prepare(request, from: account, on: network)
        } catch PrivateBalanceError.turnedOff {
            switch action {
            case .redeem, .create(_, _, .publicBalance): break
            case .create(_, _, .privateBalance), .takeBack: throw PrivateBalanceError.turnedOff
            }
            do {
                try await balances.enable(account, on: network)
            } catch is CancellationError {
                throw PrivateBalanceError.turnedOff
            }
            return try await balances.prepare(request, from: account, on: network)
        }
    }

    func simulate(
        _ preparation: PreparedPrivateTransaction,
        with coordinator: any TransactionCoordinating,
        from account: Account
    ) async throws -> ProposedTransaction<Review> {
        let (simulation, transaction) = try await coordinator.simulate(preparation)
        let lackingFunds: PrivateBalanceError =
            switch action {
            case .create(_, _, .privateBalance): .insufficientPublicBalanceForFees
            case .create(_, _, .publicBalance): .insufficientPublicBalance
            case .redeem, .takeBack: .codeUnderfunded
            }
        let networkFee = try simulation.checkedNetworkFee(lackingFunds: lackingFunds)
        let (review, kind): (Review, TransactionRecord.Kind) =
            switch transaction.effect {
            case .createCode(let new, _):
                (try creation(of: new, paying: 0, networkFee: networkFee, in: simulation, from: account),
                 .codeCreation)
            case .depositCode(let new):
                (try creation(of: new, paying: new.asset.lamports(moving: new.amount) + new.reserve,
                              networkFee: networkFee, in: simulation, from: account),
                 .codeCreation)
            case .redeem(let redemption):
                (.redemption(received: redemption.lamports, turnsOn: preparation.registers), .codeRedemption)
            case .deposit, .mergedDeposit, .spend, .merge: throw PrivateBalanceError.preparationFailed
            }
        return ProposedTransaction(
            simulation: simulation,
            review: review,
            kind: kind,
            settling: PrivateBalanceSettlement(balances: balances, transaction: transaction)
        )
    }

    /// Returns the review of a new code.
    ///
    /// - Parameters:
    ///   - new: The new code.
    ///   - paid: The SOL that the account's public balance pays beyond the fees, in lamports.
    ///   - networkFee: The network fee and the service tip, in lamports.
    ///   - simulation: The simulated transaction.
    ///   - account: The account that pays.
    /// - Returns: The review.
    /// - Throws: ``PrivateBalanceError/preparationFailed`` if the simulation doesn't report the account's SOL.
    private func creation(of new: NewRedeemCode, paying paid: UInt64, networkFee: UInt64, in simulation: Simulation,
                          from account: Account) throws -> Review {
        .creation(index: new.index, code: new.code, networkFee: networkFee,
                  privacyFee: try simulation.otherFee(of: account.address, paying: paid, receiving: 0).nonZero,
                  redeemFees: new.reserve)
    }
}
