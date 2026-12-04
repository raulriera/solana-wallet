import RPC

/// Reads an account's private balance again.
struct PrivateBalanceRefreshAction {
    let privateBalances: PrivateBalanceStore
    let account: Account
    let network: Network

    /// Reads the private balance again, or waits for the read that's running.
    func callAsFunction() async {
        await privateBalances.refresh(account, on: network)
    }
}
