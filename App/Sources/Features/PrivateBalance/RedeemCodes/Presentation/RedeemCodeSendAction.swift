import Portfolio
import Privacy
import RPC

/// Opens a new code of an account's asset from its private balance.
@MainActor
struct RedeemCodeSendAction {
    let privateBalances: PrivateBalanceStore
    let portfolios: PortfolioStore
    /// The pool's asset that the code holds.
    let privateAsset: PrivateAsset
    let account: Account
    let network: Network

    /// Whether the account can put an amount of the asset in a code.
    var isAvailable: Bool {
        guard let holding else { return false }
        return privateBalances.canCreateCode(of: holding, for: account, on: network)
    }

    /// The account's public holding of the asset, or `nil` without one.
    private var holding: Holding? {
        portfolios.portfolio(for: account, on: network)?.holdings.first { PrivateAsset($0.id) == privateAsset }
    }

    /// Opens a new code with an empty amount.
    ///
    /// - Returns: The new code, or `nil` when the account can't put an amount of the asset in a code.
    func callAsFunction() -> PrivateAmount<NewRedeemCodePurpose>? {
        holding.flatMap { privateBalances.newCode(of: $0, for: account, on: network) }
    }
}
