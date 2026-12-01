import Foundation
import Privacy
import Transactions

/// A redeem code that an account created, as this device keeps it.
nonisolated struct RedeemCodeRecord: Codable, Equatable, Sendable {
    let index: UInt32
    /// The asset that the code holds.
    let asset: PrivateAsset
    /// The amount that the code holds, in the asset's smallest unit.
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
        self.init(index: new.index, asset: new.asset, amount: new.amount, reserve: new.reserve, created: created,
                  fundingSignature: fundingSignature)
    }

    /// Returns whether a redeem or a take-back may have swept the code, from its one-time account's lamports.
    ///
    /// - Parameter lamports: The one-time account's lamports, or `nil` when they're unknown.
    /// - Returns: `true` for a code without a reserve, or while the one-time account holds less than the reserve.
    func mayBeSwept(holding lamports: UInt64?) -> Bool {
        reserve == 0 || lamports.map { $0 < reserve } == true
    }

    /// The amount that the code holds, with its asset's decimals.
    var tokenAmount: TokenAmount { TokenAmount(amount: amount, of: asset.displayAsset) }
}
