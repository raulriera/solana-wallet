import Transactions

extension TokenAmount {
    /// Creates an amount of an asset from its smallest unit.
    ///
    /// - Parameters:
    ///   - amount: The amount in the asset's smallest unit.
    ///   - asset: The asset whose decimals the amount uses.
    nonisolated init(amount: UInt64, of asset: Asset) {
        switch asset {
        case .nativeSOL: self.init(lamports: amount)
        case .token(let mint): self.init(amount: amount, decimals: mint.decimals)
        }
    }
}
