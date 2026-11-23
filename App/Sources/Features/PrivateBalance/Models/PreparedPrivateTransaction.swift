import Privacy
import RPC
import Redaction
import Transactions

/// A private-balance transaction ready for review.
nonisolated struct PreparedPrivateTransaction: Sendable, Redacted {
    /// What a succeeded transaction changes in the account's private balance.
    enum Effect: Sendable {
        /// A deposit of an amount of an asset, in its smallest unit, into the account's private balance.
        case deposit(UInt64, of: PrivateAsset)
        /// A deposit of an amount of an asset, in its smallest unit, into the account's private balance, after a merge
        /// of the account's notes of the asset into one note of the account in the same transaction.
        case mergedDeposit(UInt64, of: PrivateAsset, merge: PrivateSpend)
        /// A spend of the account's notes into a private transfer or a public withdrawal.
        case spend(PrivateSpend)
        /// A spend of the account's notes into one note of the account, before a send or withdrawal that needs too
        /// many notes, and the number of transactions that the request still needs after it, which is at least one.
        case merge(PrivateSpend, following: Int)
        /// A spend that funds a new redeem code at an index of the code root, with a reserve in lamports.
        case createCode(PrivateSpend, index: UInt32, code: RedeemCode, reserve: UInt64)
        /// A deposit of public SOL, in lamports, that funds a new redeem code at an index of the code root, with a
        /// reserve in lamports.
        case depositCode(UInt64, index: UInt32, code: RedeemCode, reserve: UInt64)
        /// A redeem or take-back of a code.
        case redeem(Redemption)
    }

    let instructions: [Instruction]
    /// The account whose private balance the transaction changes.
    let account: Account
    let network: Network
    let effect: Effect
    /// Whether the transaction also registers the account's private-balance keys.
    let registers: Bool
    /// The accounts that sign, in signing order, where the first pays.
    let authorities: [Authority]

    /// Returns the transaction with a redeem or take-back's network fee charged to its trailing deposit.
    ///
    /// - Parameter fee: The network fee and the service tip, in lamports.
    /// - Returns: The charged transaction.
    /// - Throws: ``PrivateBalanceError/codeUnderfunded`` if the fee exceeds the SOL left for it, or a validation
    ///   error.
    func withNetworkFee(_ fee: UInt64) throws -> PreparedPrivateTransaction {
        guard case .redeem(let redemption) = effect else { return self }
        let charged = try redemption.charging(fee)
        return PreparedPrivateTransaction(instructions: try charged.transactionInstructions, account: account,
                                          network: network, effect: .redeem(charged), registers: registers,
                                          authorities: authorities)
    }
}
