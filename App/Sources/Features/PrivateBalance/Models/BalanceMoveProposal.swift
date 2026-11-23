import Foundation
import Privacy
import RPC
import Transactions

/// A proposed move of the account's asset between its public and private balances, or to a recipient's private balance.
struct BalanceMoveProposal: TransactionProposal {
    /// The balance that the asset leaves and the one that it reaches.
    nonisolated enum Direction: Hashable, Sendable {
        case toPrivate
        case toPublic
        /// From the account's private balance to a recipient's private balance, with the warnings about the
        /// recipient, most serious first.
        case toRecipient(PaymentRecipient, warnings: [RecipientWarning])

        /// Returns the direction of a send to a recipient, with the review's warnings about them.
        ///
        /// - Parameters:
        ///   - recipient: The recipient of the send.
        ///   - context: The person's own history that the warnings check the recipient against.
        /// - Returns: The direction to the recipient's private balance.
        static func send(to recipient: PaymentRecipient, in context: RecipientContext) -> Self {
            .toRecipient(recipient, warnings: RecipientClassifier.review.warnings(for: recipient.address, in: context))
        }

        /// The balance of the account that the move spends.
        var source: PaymentModel.Balance {
            switch self {
            case .toPrivate: .publicBalance
            case .toPublic, .toRecipient: .privateBalance
            }
        }

        /// Returns the title of a move of a token in this direction.
        ///
        /// - Parameter symbol: The token's symbol, such as SOL.
        /// - Returns: The title, such as Make SOL Private.
        func title(of symbol: String) -> LocalizedStringResource {
            switch self {
            case .toPrivate:
                LocalizedStringResource(
                    "Make \(symbol) Private",
                    comment: "Title of moving a token into the private balance. The variable is the token's symbol, such as SOL or USDC."
                )
            case .toPublic:
                LocalizedStringResource(
                    "Make \(symbol) Public",
                    comment: "Title of moving a token out of the private balance. The variable is the token's symbol, such as SOL or USDC."
                )
            case .toRecipient:
                LocalizedStringResource(
                    "Send \(symbol) Privately",
                    comment: "Title of sending a token from the private balance to another person's private balance. The variable is the token's symbol, such as SOL or USDC."
                )
            }
        }
    }

    /// The move's costs and pending change.
    nonisolated struct Review: Equatable, Sendable {
        /// The network fee with any service tip, in lamports, of every transaction that the move needs.
        let networkFee: UInt64
        /// The fee of the account's first registration, in lamports, or `nil` when it's registered.
        let registrationFee: UInt64?
        /// The pool's fee for the trees that the spend writes, in lamports, of every transaction that the move
        /// needs, or `nil` when there's none.
        let privacyFee: UInt64?
        /// The change returned to the private balance, in the asset's smallest unit, or `nil` when there's none.
        let pendingChange: UInt64?
        /// The rent that opens the account's token account for a withdrawal, in lamports, or `nil` when it has one.
        let accountDeposit: UInt64?
    }

    typealias Error = PrivateBalanceError

    let direction: Direction
    let asset: Asset
    /// The pool's asset of ``asset``.
    let privateAsset: PrivateAsset
    /// The amount of the asset that moves.
    let sent: TokenAmount
    let balances: any PrivateBalancing

    /// The move's title, such as Make USDC Private.
    var title: LocalizedStringResource { direction.title(of: asset.displaySymbol) }

    var refreshInterval: Duration { .seconds(30) }

    func prepare(from account: Account, on network: Network) async throws -> PreparedPrivateTransaction {
        let request: PrivateTransactionRequest =
            switch direction {
            case .toPrivate: .deposit(sent.amount, of: privateAsset)
            case .toPublic: .withdraw(sent.amount, of: privateAsset, to: account.address)
            case .toRecipient(let recipient, _): .send(sent.amount, of: privateAsset, to: recipient.address)
            }
        return try await balances.prepare(request, from: account, on: network)
    }

    func simulate(_ preparation: PreparedPrivateTransaction, with coordinator: any TransactionCoordinating,
                  from account: Account) async throws -> ProposedTransaction<Review> {
        let (simulation, transaction) = try await coordinator.simulate(preparation)
        let lackingFunds: PrivateBalanceError =
            switch direction {
            case .toPrivate where privateAsset == .nativeSOL: .insufficientPublicBalance
            case .toPrivate, .toPublic, .toRecipient: .insufficientPublicBalanceForFees
            }
        let networkFee = try simulation.checkedNetworkFee(lackingFunds: lackingFunds)
        let movedLamports = privateAsset.lamports(moving: sent.amount)
        let review: Review
        let kind: TransactionRecord.Kind =
            switch direction {
            case .toPrivate: .privateDeposit
            case .toPublic: .privateWithdrawal
            case .toRecipient: .privatePayment
            }
        var followingTransactions = 0
        switch preparation.effect {
        case .deposit:
            let registrationFee = preparation.registers
                ? try simulation.otherFee(of: account.address, paying: movedLamports, receiving: 0) : nil
            review = Review(networkFee: networkFee, registrationFee: registrationFee, privacyFee: nil,
                            pendingChange: nil, accountDeposit: nil)
        case .mergedDeposit:
            let privacyFee = try simulation.otherFee(of: account.address, paying: movedLamports, receiving: 0)
            review = Review(networkFee: networkFee, registrationFee: nil, privacyFee: privacyFee.nonZero,
                            pendingChange: nil, accountDeposit: nil)
        case .spend(let spend):
            let accountDeposit = spend.openedAccounts.compactMap { openingDeposit(of: $0, in: simulation) }
                .reduce(0, +).nonZero
            let receivedLamports: UInt64 =
                switch direction {
                case .toRecipient: 0
                case .toPrivate, .toPublic: movedLamports
                }
            let privacyFee = try simulation.otherFee(
                of: account.address,
                paying: accountDeposit ?? 0,
                receiving: receivedLamports
            )
            review = Review(
                networkFee: networkFee,
                registrationFee: nil,
                privacyFee: privacyFee.nonZero,
                pendingChange: spend.receivedAmount.nonZero,
                accountDeposit: accountDeposit
            )
        case .merge(let merge, let following):
            let privacyFee = try simulation.otherFee(of: account.address, paying: 0, receiving: 0)
            try checkFees(of: following, networkFee: networkFee, privacyFee: privacyFee, after: simulation, for: account)
            let transactions = UInt64(following) + 1
            review = Review(networkFee: networkFee * transactions, registrationFee: nil,
                            privacyFee: (privacyFee * transactions).nonZero,
                            pendingChange: merge.receivedAmount.nonZero, accountDeposit: nil)
            followingTransactions = following
        case .createCode, .depositCode, .redeem:
            throw PrivateBalanceError.preparationFailed
        }
        return ProposedTransaction(simulation: simulation, review: review, kind: kind,
                                   settling: PrivateBalanceSettlement(balances: balances, transaction: transaction),
                                   followingTransactions: followingTransactions)
    }

    /// Checks that the account's public SOL after a simulated transaction covers the fees of the transactions that
    /// follow it, so that a move whose public SOL doesn't cover the fees of all its transactions is refused before
    /// any is sent.
    ///
    /// Each following transaction is estimated to cost what the simulated one does.
    ///
    /// - Parameters:
    ///   - following: The number of transactions that follow the simulated one.
    ///   - networkFee: The simulated transaction's network fee and service tip, in lamports.
    ///   - privacyFee: The simulated transaction's other fees, in lamports.
    ///   - simulation: The simulated transaction.
    ///   - account: The account whose public SOL pays.
    /// - Throws: ``PrivateBalanceError/insufficientPublicBalanceForFees`` if the SOL doesn't cover the fees, or
    ///   ``PrivateBalanceError/preparationFailed`` if the simulation doesn't report the account's SOL or the fees
    ///   exceed a 64-bit integer.
    private func checkFees(of following: Int, networkFee: UInt64, privacyFee: UInt64, after simulation: Simulation,
                           for account: Account) throws {
        guard let change = simulation.solChange(of: account.address) else { throw PrivateBalanceError.preparationFailed }
        let (fee, feeOverflow) = networkFee.addingReportingOverflow(privacyFee)
        let (fees, feesOverflow) = fee.multipliedReportingOverflow(by: UInt64(following))
        guard !feeOverflow, !feesOverflow else { throw PrivateBalanceError.preparationFailed }
        guard change.after >= fees else { throw PrivateBalanceError.insufficientPublicBalanceForFees }
    }

    /// Returns the rent that a simulation pays into a token account that it opens.
    ///
    /// - Parameters:
    ///   - tokenAccount: The token account.
    ///   - simulation: The simulated move.
    /// - Returns: The account's rent in lamports, or `nil` when the simulation doesn't open it.
    private func openingDeposit(of tokenAccount: Address, in simulation: Simulation) -> UInt64? {
        guard let change = simulation.solChange(of: tokenAccount), change.before == 0 else { return nil }
        return change.after
    }
}

extension BalanceMoveProposal.Direction: PrivateAmountPurpose {
    func proposal(sending sent: TokenAmount, of asset: Asset, as privateAsset: PrivateAsset,
                  balances: any PrivateBalancing) -> BalanceMoveProposal {
        BalanceMoveProposal(direction: self, asset: asset, privateAsset: privateAsset, sent: sent, balances: balances)
    }
}
