/// A screen of an account's open codes that a token's details push.
enum RedeemCodeRoute: Hashable {
    /// The list of open codes.
    case codes
    /// The open code at an index.
    case code(index: UInt32)
}
