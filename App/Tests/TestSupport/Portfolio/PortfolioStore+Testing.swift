@testable import RPC
@testable import Pubkey

extension PortfolioStore {
    static func serving(_ service: Service) -> PortfolioStore {
        PortfolioStore(prices: JupiterPriceProvider(transport: HTTPResponses([:])), currency: .inMemory(),
                       rpcStore: .inMemory(), priceStore: .inMemory()) { _, _ in service }
    }
}
