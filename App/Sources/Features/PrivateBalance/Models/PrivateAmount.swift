import Foundation
import Privacy
import RPC
import Transactions

/// An amount of an account's private-balance asset being typed, which opens the review of what the amount is for.
@MainActor
struct PrivateAmount<Purpose: PrivateAmountPurpose>: Identifiable, Hashable {
    let purpose: Purpose
    /// The pool's asset of the token.
    let privateAsset: PrivateAsset
    /// The amount being typed.
    let payment: PaymentModel
    let account: Account
    let network: Network
    let privateBalances: PrivateBalanceStore

    var id: ObjectIdentifier { ObjectIdentifier(payment) }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    /// The keypad's title, such as Make SOL Private.
    var title: LocalizedStringResource { purpose.title(of: payment.token.asset.displaySymbol) }

    /// Creates an empty amount.
    ///
    /// - Parameters:
    ///   - purpose: What the amount is for.
    ///   - token: The asset of the amount, whose balance is the most that the amount can be.
    ///   - privateAsset: The pool's asset of the token.
    ///   - account: The account whose balance the amount leaves.
    ///   - network: The network of the account's balances.
    ///   - privateBalances: The store of every account's private balance.
    init(_ purpose: Purpose, token: PaymentToken, privateAsset: PrivateAsset, account: Account, network: Network,
         privateBalances: PrivateBalanceStore) {
        payment = PaymentModel(tokens: [token], currencyCode: "USD", source: purpose.source)
        self.purpose = purpose
        self.privateAsset = privateAsset
        self.account = account
        self.network = network
        self.privateBalances = privateBalances
    }

    /// Creates the review of the typed amount.
    ///
    /// - Returns: The review of what the amount is for.
    /// - Throws: The proposal's `preparationFailed` error for an amount that can't be sent, or the error of creating
    ///   the network's transaction coordinator.
    func review() throws -> TransactionReviewModel<Purpose.Proposal> {
        guard let sent = payment.sent else { throw Purpose.Proposal.Error.preparationFailed }
        return try privateBalances.review(for: account, on: network) {
            purpose.proposal(sending: sent, of: payment.token.asset, as: privateAsset, balances: $0)
        }
    }
}
