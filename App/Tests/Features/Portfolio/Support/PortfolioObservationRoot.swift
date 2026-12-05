import SwiftUI
@testable import Pubkey

struct PortfolioObservationRoot: View {
    let portfolios: PortfolioStore
    let shown: ShownWallet
    var rpcStore = RPCStore.inMemory()

    var body: some View {
        Color.clear
            .observation(of: shown.account, on: shown.network, in: PortfolioStore.self)
            .environment(portfolios)
            .environment(rpcStore)
            .task { await rpcStore.load() }
            .environment(\.scenePhase, shown.phase)
    }
}
