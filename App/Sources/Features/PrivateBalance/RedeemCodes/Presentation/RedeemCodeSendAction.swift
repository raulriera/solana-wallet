import Portfolio
import Privacy
import RPC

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

    /// Whether the account can put an amount of the asset in a code.
    var isAvailable: Bool { callAsFunction() != nil }

    /// Opens a new code with an empty amount.
    ///
    /// - Returns: The new code, or `nil` when the account can't put an amount of the asset in a code.
    func callAsFunction() -> PrivateAmount<NewRedeemCodePurpose>? {
        portfolios.portfolio(for: account, on: network)?.holdings
            .first { PrivateAsset($0.id) == privateAsset }
            .flatMap { privateBalances.newCode(of: $0, for: account, on: network) }
    }
}
