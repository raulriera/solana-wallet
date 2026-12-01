import Privacy
import Redaction

/// A redeem code that a transaction funds: its index of the code root, the code, and what the code holds.
nonisolated struct NewRedeemCode: Sendable, Equatable, Redacted {
    let index: UInt32
    let code: RedeemCode
    let asset: PrivateAsset
    /// The amount that the code holds, in the asset's smallest unit.
    let amount: UInt64
    /// The public SOL that pays for redeeming the code, in lamports.
    let reserve: UInt64
}
