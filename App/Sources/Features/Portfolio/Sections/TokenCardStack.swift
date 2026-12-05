import Portfolio
import SwiftUI
import Transactions

/// Lists the wallet's tokens as overlapping cards tucked into a pocket.
struct TokenCardStack: View {
    @Binding var selection: Asset.ID?
    @Binding var preferredColumn: NavigationSplitViewColumn
    let holdings: [Holding]
    /// The assets that the account also holds privately.
    let privateAssets: Set<Asset.ID>

    var body: some View {
        List {
            VStack(spacing: 0) {
                ForEach(holdings) { holding in
                    TokenCardOption(selection: $selection, preferredColumn: $preferredColumn, id: holding.id) {
                        TokenCard(symbol: holding.asset.displaySymbol, name: holding.asset.displayName,
                                  balance: holding.balance, value: holding.knownValue,
                                  change: holding.valuation?.dayChange, imageURL: holding.logoURL,
                                  isHeldPrivately: privateAssets.contains(holding.id))
                    }
                }
            }
            .padding(.bottom, 24)
            .clipShape(PocketClip())
            .overlay {
                PocketLip().stroke(.black.opacity(0.35)).offset(y: -0.5)
                PocketLip().stroke(.white.opacity(0.7)).offset(y: 0.5)
            }
            .padding(.top, 20)
            .padding(.bottom, 120)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        .listStyle(.sidebar)
    }
}
