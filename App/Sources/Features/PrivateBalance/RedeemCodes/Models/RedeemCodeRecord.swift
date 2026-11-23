import Foundation

/// A redeem code that an account created, as this device keeps it.
nonisolated struct RedeemCodeRecord: Codable, Equatable, Sendable {
    let index: UInt32
    /// The code's private SOL, in lamports.
    let amount: UInt64
    /// The code's public SOL that pays for redeeming it, in lamports.
    let reserve: UInt64
    /// When the code's funding succeeded or this device found the code.
    let created: Date
    let fundingSignature: String
}

nonisolated extension RedeemCodeRecord {
    /// Creates the record of a new code whose funding succeeded.
    ///
    /// - Parameters:
    ///   - new: The new code.
    ///   - created: When the code's funding settled.
    ///   - fundingSignature: The signature of the transaction that funded the code.
    init(_ new: NewRedeemCode, created: Date, fundingSignature: String) {
        self.init(index: new.index, amount: new.amount, reserve: new.reserve, created: created,
                  fundingSignature: fundingSignature)
    }
}
