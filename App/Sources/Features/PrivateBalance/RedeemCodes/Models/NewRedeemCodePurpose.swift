import Foundation
import Privacy
import Transactions

/// A new Cash Code that the account's private balance pays for.
struct NewRedeemCodePurpose: PrivateAmountPurpose {
    var source: PaymentModel.Balance { .privateBalance }

    func title(of symbol: String) -> LocalizedStringResource { "Cash Code" }

    func proposal(sending sent: TokenAmount, of asset: Asset, as privateAsset: PrivateAsset,
                  balances: any PrivateBalancing) -> NewRedeemCodeProposal {
        NewRedeemCodeProposal(amount: sent.amount, asset: privateAsset, balances: balances)
    }
}

extension PrivateAmountPurpose where Self == NewRedeemCodePurpose {
    static var newCode: Self { NewRedeemCodePurpose() }
}
