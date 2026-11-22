import Privacy
import RPC

/// A new redeem code of an account's private asset, with the amount being typed.
@MainActor
struct RedeemCodeSend: Identifiable {
    /// The pool's asset that the code holds.
    let privateAsset: PrivateAsset
    /// The amount being typed.
    let payment: PaymentModel
    let account: Account
    let network: Network

    var id: ObjectIdentifier { ObjectIdentifier(payment) }

    /// Creates a code with an empty amount.
    ///
    /// - Parameters:
    ///   - token: The asset that the code holds, whose available private balance is the most that the code can hold.
    ///   - privateAsset: The pool's asset of the token.
    ///   - account: The account that creates the code.
    ///   - network: The network that the code is created on.
    init(token: PaymentToken, privateAsset: PrivateAsset, account: Account, network: Network) {
        payment = PaymentModel(tokens: [token], currencyCode: "USD", source: .privateBalance)
        self.privateAsset = privateAsset
        self.account = account
        self.network = network
    }
}
