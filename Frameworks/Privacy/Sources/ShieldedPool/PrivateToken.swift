public import Transactions

/// A token that private balances hold, with its mint and the pool's ID of it.
///
/// The built-in tokens create their mint addresses with `try!`. Each address is a constant in this file, and
/// decoding a constant gives the same result on every run, so a mistyped address fails every test that reads
/// the tokens.
public struct PrivateToken: Hashable, Sendable {
    // swift-format-ignore: NeverUseForceTry
    /// Mainnet USDC.
    public static let usdc = PrivateToken(address: try! Address("EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v"),
                                          name: "USD Coin", symbol: "USDC", poolID: 3)

    // swift-format-ignore: NeverUseForceTry
    /// Mainnet USDT.
    public static let usdt = PrivateToken(address: try! Address("Es9vMFrzaCERmJfrF4H2FYD4KCoNkY11McCe8BenwNYB"),
                                          name: "Tether USD", symbol: "USDT", poolID: 19)

    // swift-format-ignore: NeverUseForceTry
    /// Devnet USDC.
    public static let devnetUSDC = PrivateToken(address: try! Address("4zMMC9srt5Ri5X14GAgXhaHii3GnPAEERYPJgZJDncDU"),
                                                name: "USD Coin", symbol: "USDC", poolID: 59)

    /// The tokens that private balances hold.
    static let supported = [usdc, usdt, devnetUSDC]

    public let mint: Mint

    /// The pool's ID of the token.
    let poolID: UInt64

    /// Creates the supported token of a mint, or `nil` for a mint that private balances don't hold.
    ///
    /// - Parameter address: The token's mint address.
    init?(address: Address) {
        guard let token = Self.supported.first(where: { $0.mint.address == address }) else { return nil }
        self = token
    }

    /// Creates a supported token, which every token program of the pool holds with six decimals.
    ///
    /// - Parameters:
    ///   - address: The token's mint address.
    ///   - name: The token's display name.
    ///   - symbol: The token's ticker symbol.
    ///   - poolID: The pool's ID of the token.
    private init(address: Address, name: String, symbol: String, poolID: UInt64) {
        mint = Mint(address: address, program: .token, decimals: 6,
                    metadata: TokenMetadata(name: name, symbol: symbol))
        self.poolID = poolID
    }
}
