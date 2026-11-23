import Privacy
import Testing
import Transactions
@testable import RPC
@testable import widgets

extension PrivateAmount {
    static func fixture(_ purpose: Purpose, of asset: Asset, transactions: TransactionStore = .unused) async throws
        -> Self {
        let balance =
            switch asset {
            case .nativeSOL: TokenAmount(lamports: 1_500_000_000)
            case .token(let mint): TokenAmount(amount: 1_500_000, decimals: mint.decimals)
            }
        return Self(purpose, token: PaymentToken(asset: asset, balance: balance, price: nil),
                    privateAsset: try #require(PrivateAsset(asset.id)),
                    account: try await PrivateBalanceFixtures.account(), network: .devnet,
                    privateBalances: try PrivateBalanceStore.fixture(HTTPResponses([:]), transactions: transactions))
    }
}
