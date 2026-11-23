import Foundation
import Privacy

/// A private-balance error that an alert explains.
nonisolated enum PrivateBalanceError: TransactionReviewError, CaseIterable {
    /// The account's derivation path has no private-balance keys.
    case unsupportedAccount
    case registeredWithOtherKeys
    /// This device has no private-balance keys for the account.
    case turnedOff
    /// The selected provider doesn't serve the network, or the pool has no tree for new notes.
    case unavailable
    case recipientUnregistered
    /// The account's spendable private balance doesn't cover the amount.
    case insufficientBalance
    /// The account's spendable private balance covers a new code's amount but not the fees that the code holds.
    case insufficientBalanceForRedeemFees
    /// The amount needs more of the account's private notes than one transaction spends.
    case tooManyNotes
    /// The account's public SOL doesn't cover the amount and the fees of moving SOL to its private balance.
    case insufficientPublicBalance
    /// The account's public SOL doesn't cover the fees of moving a token between its balances.
    case insufficientPublicBalanceForFees
    case preparationFailed
    case notSent
    case notFinished
    case invalidCode
    case codeForOtherNetwork
    /// The redeem code was already redeemed or taken back.
    case codeRedeemed
    /// The redeem code's public SOL doesn't cover the fees of redeeming it.
    case codeUnderfunded
    /// The indexer doesn't report the redeem code's private amount yet.
    case codeNotReady
    /// Turning private balances on failed for another reason.
    case turnOnFailed

    var errorDescription: String? {
        switch self {
        case .unsupportedAccount, .registeredWithOtherKeys, .turnedOff, .unavailable:
            String(localized: "Private Balance Unavailable")
        case .recipientUnregistered, .insufficientBalance, .insufficientBalanceForRedeemFees:
            String(localized: "Can't Complete Transaction")
        case .tooManyNotes:
            String(localized: "Amount Too Large for One Transaction")
        case .insufficientPublicBalance, .insufficientPublicBalanceForFees:
            String(localized: "Not Enough SOL")
        case .preparationFailed:
            String(localized: "Can't Prepare Transaction")
        case .notSent:
            String(localized: "Couldn't Send Transaction")
        case .notFinished:
            String(localized: "Couldn't Finish Transaction")
        case .invalidCode, .codeForOtherNetwork, .codeRedeemed, .codeUnderfunded, .codeNotReady:
            String(localized: "Can't Use Code")
        case .turnOnFailed:
            String(localized: "Couldn't Turn On Private Balance")
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .unsupportedAccount:
            String(localized: "Private balances aren't available for this kind of account.")
        case .registeredWithOtherKeys:
            String(localized: "This account turned on private balances in another app, so this app can't read them.")
        case .turnedOff:
            String(localized: "Turn on private balances for this account first.")
        case .unavailable:
            String(localized: "Private balances aren't available on this network with the selected provider.")
        case .recipientUnregistered:
            String(localized: "This person hasn't turned on private balances. You can send a regular payment instead.")
        case .insufficientBalance:
            String(localized: "Your private balance doesn't cover this amount. Recently received funds can take a moment to become available.")
        case .insufficientBalanceForRedeemFees:
            String(localized: "This amount leaves nothing for the redeem fees. Use a smaller amount.")
        case .tooManyNotes:
            String(localized: "Your private balance is made of many small payments. Use a smaller amount, then use the rest in another transaction.")
        case .insufficientPublicBalance:
            String(localized: "Your public balance doesn't cover this amount and the fees. Try a smaller amount.")
        case .insufficientPublicBalanceForFees:
            String(localized: "Your public balance must cover the fees. Add SOL to it, then try again.")
        case .preparationFailed:
            String(localized: "This transaction couldn't be prepared. Try again.")
        case .notSent:
            String(localized: "Nothing left your wallet. Try again in a moment.")
        case .notFinished:
            String(localized: "Your transaction was not sent. A network fee was paid for a step that was completed. Try again to continue.")
        case .invalidCode:
            String(localized: "Check that you copied the whole code.")
        case .codeForOtherNetwork:
            String(localized: "This code is for another network.")
        case .codeRedeemed:
            String(localized: "This code was already used or cancelled.")
        case .codeUnderfunded:
            String(localized: "This code can't cover its fees.")
        case .codeNotReady:
            String(localized: "This code is new. Try again in a minute.")
        case .turnOnFailed:
            String(localized: "Private balances couldn't be turned on for this account. Try again.")
        }
    }

    var canRetry: Bool { [.preparationFailed, .notSent, .notFinished].contains(self) }
}

extension PrivateBalanceError {
    /// Returns the error for an account whose public SOL doesn't cover a transaction that moves an amount of an asset
    /// out of one of its balances.
    ///
    /// - Parameters:
    ///   - amount: The amount that moves, in the asset's smallest unit.
    ///   - asset: The asset that moves.
    ///   - source: The balance that the amount leaves.
    /// - Returns: ``insufficientPublicBalance`` when the public SOL also pays the amount, or
    ///   ``insufficientPublicBalanceForFees`` when it pays only the fees.
    static func lackingPublicSOL(moving amount: UInt64, of asset: PrivateAsset, from source: PaymentModel.Balance)
        -> Self {
        source == .publicBalance && asset.lamports(moving: amount) > 0
            ? .insufficientPublicBalance : .insufficientPublicBalanceForFees
    }
}
