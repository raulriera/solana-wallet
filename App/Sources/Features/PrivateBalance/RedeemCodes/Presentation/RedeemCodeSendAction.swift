import Portfolio
import Privacy
import RPC

/// Opens a new code of an account's private asset, while the account has some of it available.
@MainActor
struct RedeemCodeSendAction {
    let privateBalances: PrivateBalanceStore
    let portfolios: PortfolioStore
    /// The pool's asset that the code holds.
    let privateAsset: PrivateAsset
    let account: Account
    let network: Network

    /// Whether the account has an available private amount of the asset.
    var isAvailable: Bool { token != nil }

    /// Opens a new code with an empty amount.
    ///
    /// - Returns: The new code, or `nil` without an available private amount of the asset.
    func callAsFunction() -> RedeemCodeSend? {
        token.map {
            RedeemCodeSend(token: $0, privateAsset: privateAsset, account: account, network: network,
                           privateBalances: privateBalances)
        }
    }

    /// The asset with its available private amount, or `nil` without one.
    private var token: PaymentToken? {
        portfolios.portfolio(for: account, on: network)?.holdings
            .first { PrivateAsset($0.id) == privateAsset }
            .flatMap { privateBalances.token(of: $0, from: .privateBalance, for: account, on: network) }
    }
}
