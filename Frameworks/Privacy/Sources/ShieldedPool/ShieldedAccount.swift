public import CryptoKit
import ModularArithmetic
public import Redaction
public import Transactions

/// An account's signing address and the keys that spend its UTXOs and open its notes.
public struct ShieldedAccount: Sendable, Redacted {
    public let signingAddress: Address

    let nullifierKey: NullifierKey

    let viewingKey: Curve25519.KeyAgreement.PrivateKey

    /// The account's view tags: its signing address, then the `u`-coordinate of its viewing public key.
    let viewTags: [[UInt8]]

    /// The owner hash that the account's UTXOs hold.
    let owner: Poseidon.Element

    /// The account's shielded address.
    public var recipient: Recipient {
        get throws {
            try Recipient(
                signingAddress: signingAddress, nullifierPublicKey: nullifierKey.publicKey, viewingPublicKey: viewingKey.publicKey
            )
        }
    }

    /// Creates an account from its signing address and private-balance keys.
    ///
    /// - Parameters:
    ///   - signingAddress: The account's Ed25519 signing address.
    ///   - nullifierSecret: The 31-byte nullifier secret.
    ///   - viewingKey: The X25519 viewing key.
    /// - Throws: ``NullifierKey/ValidationError/invalidSecretLength`` for a nullifier secret of
    ///   another length.
    public init(signingAddress: Address, nullifierSecret: SymmetricKey, viewingKey: Curve25519.KeyAgreement.PrivateKey) throws {
        self.signingAddress = signingAddress
        nullifierKey = try NullifierKey(secret: nullifierSecret)
        self.viewingKey = viewingKey
        viewTags = [signingAddress.bytes, Array(viewingKey.publicKey.rawRepresentation)]
        owner = OwnerIdentity.ownerHash(
            signingPublicKey: signingAddress.bytes, nullifierPublicKey: nullifierKey.publicKey
        )
    }
}
