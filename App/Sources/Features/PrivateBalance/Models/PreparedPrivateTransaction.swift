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
        /// A spend of the account's notes that funds a new redeem code.
        case createCode(NewRedeemCode, spend: PrivateSpend)
        /// A deposit from the account's public balance that funds a new redeem code.
        case depositCode(NewRedeemCode)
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

nonisolated extension PreparedPrivateTransaction.Effect {
    /// Returns an account's notes after a succeeded transaction with this effect.
    ///
    /// A deposit that merges notes spends the merged notes and keeps the merged total and the deposit pending as the
    /// transaction's one pending amount.
    ///
    /// - Parameters:
    ///   - notes: The account's notes before the transaction.
    ///   - signature: The transaction's signature.
    /// - Returns: The notes afterward, or `nil` when the effect leaves them as they are.
    /// - Throws: An error if the notes can't record the transaction.
    func recording(in notes: NoteSyncState, signature: String) throws -> NoteSyncState? {
        switch self {
        case .deposit(let amount, let asset): try notes.recording(depositOf: amount, of: asset, signature: signature)
        case .mergedDeposit(let amount, let asset, let merge):
            try notes.recording(depositOf: amount + merge.receivedAmount, of: asset, signature: signature)
                .recording(merge, signature: signature)
        case .spend(let spend), .merge(let spend, _), .createCode(_, let spend):
            try notes.recording(spend, signature: signature)
        case .redeem(let redemption):
            try notes.recording(depositOf: redemption.received.amount, of: redemption.asset, signature: signature)
        case .depositCode: nil
        }
    }
}
