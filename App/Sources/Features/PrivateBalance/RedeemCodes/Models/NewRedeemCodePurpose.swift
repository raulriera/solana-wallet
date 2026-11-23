import Foundation
import Privacy
import Transactions

/// A new Cash Code that one of the account's balances pays for.
struct NewRedeemCodePurpose: PrivateAmountPurpose {
    let source: PaymentModel.Balance

    func title(of symbol: String) -> LocalizedStringResource { "Cash Code" }

    func proposal(sending sent: TokenAmount, of asset: Asset, as privateAsset: PrivateAsset,
                  balances: any PrivateBalancing) -> NewRedeemCodeProposal {
        NewRedeemCodeProposal(amount: sent.amount, asset: privateAsset, balance: source, balances: balances)
    }
}

extension PrivateAmountPurpose where Self == NewRedeemCodePurpose {
    /// Returns a new Cash Code that one of the account's balances pays for.
    ///
    /// - Parameter source: The balance that the code's amount leaves.
    /// - Returns: The new code's purpose.
    static func newCode(from source: PaymentModel.Balance) -> Self { NewRedeemCodePurpose(source: source) }
}
