import Foundation
import Privacy
import RPC
import Transactions

/// A new redeem code of an account's private asset, with the amount being typed.
@MainActor
struct RedeemCodeSend: Identifiable, ReviewableAmount {
    /// The pool's asset that the code holds.
    let privateAsset: PrivateAsset
    /// The balance that the code's amount leaves.
    let source: PaymentModel.Balance
    /// The amount being typed.
    let payment: PaymentModel
    let account: Account
    let network: Network
    let privateBalances: PrivateBalanceStore

    var id: ObjectIdentifier { ObjectIdentifier(payment) }

    var title: LocalizedStringResource { "Cash Code" }

    /// Creates a code with an empty amount.
    ///
    /// - Parameters:
    ///   - token: The asset that the code holds, whose balance is the most that the code can hold.
    ///   - source: The balance that the code's amount leaves.
    ///   - privateAsset: The pool's asset of the token.
    ///   - account: The account that creates the code.
    ///   - network: The network that the code is created on.
    ///   - privateBalances: The store of every account's private balance.
    init(token: PaymentToken, source: PaymentModel.Balance, privateAsset: PrivateAsset, account: Account,
         network: Network, privateBalances: PrivateBalanceStore) {
        payment = PaymentModel(tokens: [token], currencyCode: "USD", source: source)
        self.source = source
        self.privateAsset = privateAsset
        self.account = account
        self.network = network
        self.privateBalances = privateBalances
    }

    /// Creates the review of the typed amount.
    ///
    /// - Returns: The new code's review.
    /// - Throws: ``PrivateBalanceError/preparationFailed`` for an amount that can't be sent, or the error of
    ///   creating the network's transaction coordinator.
    func review() throws -> TransactionReviewModel<NewRedeemCodeProposal> {
        guard let sent = payment.sent else { throw PrivateBalanceError.preparationFailed }
        return try privateBalances.review(for: account, on: network) {
            NewRedeemCodeProposal(amount: sent.amount, asset: privateAsset, balance: source, balances: $0)
        }
    }
}
