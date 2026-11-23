import Portfolio
import Privacy
import RPC
import Transactions

/// Opens a new code of an account's asset from its private balance while it has some available, and otherwise from
/// its public balance.
@MainActor
struct RedeemCodeSendAction {
    let privateBalances: PrivateBalanceStore
    let portfolios: PortfolioStore
    /// The pool's asset that the code holds.
    let privateAsset: PrivateAsset
    let account: Account
    let network: Network

    /// Whether the account has an amount of the asset to put in a code.
    var isAvailable: Bool { funding != nil }

    /// Opens a new code with an empty amount.
    ///
    /// - Returns: The new code, or `nil` without an amount of the asset.
    func callAsFunction() -> PrivateAmount<NewRedeemCodePurpose>? {
        funding.map {
            PrivateAmount(.newCode(from: $0.source), token: $0.token, privateAsset: privateAsset, account: account,
                          network: network, privateBalances: privateBalances)
        }
    }

    /// The asset with the amount of the balance that pays for the code, or `nil` without an amount in either balance.
    private var funding: (token: PaymentToken, source: PaymentModel.Balance)? {
        guard let holding = portfolios.portfolio(for: account, on: network)?.holdings
            .first(where: { PrivateAsset($0.id) == privateAsset })
        else { return nil }
        if let token = privateBalances.token(of: holding, from: .privateBalance, for: account, on: network) {
            return (token, .privateBalance)
        }
        guard let balance = holding.balance, balance.amount > 0,
            let token = PaymentToken(holding: holding, balance: balance, price: nil)
        else { return nil }
        return (token, .publicBalance)
    }
}
