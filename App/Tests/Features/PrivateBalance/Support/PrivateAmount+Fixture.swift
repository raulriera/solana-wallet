import Privacy
import Transactions
@testable import RPC
@testable import widgets

extension PrivateAmount {
    static func fixture(_ purpose: Purpose, of asset: PrivateAsset, transactions: TransactionStore = .unused)
        async throws -> Self {
        let balance = TokenAmount(amount: 1_500_000_000, of: asset.displayAsset)
        return Self(purpose, token: PaymentToken(asset: asset.displayAsset, balance: balance, price: nil),
                    privateAsset: asset, account: try await PrivateBalanceFixtures.account(), network: .devnet,
                    privateBalances: try PrivateBalanceStore.fixture(HTTPResponses([:]), transactions: transactions))
    }
}
