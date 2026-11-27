import Redaction

/// A redeem code that an account created and whose one-time account still holds SOL.
nonisolated struct OutstandingRedeemCode: Sendable, Equatable, Identifiable, Redacted {
    let record: RedeemCodeRecord
    let code: RedeemCode

    var id: UInt32 { record.index }
}
