import Observation
@testable import Pubkey

@MainActor
@Observable
final class OpenedAccount {
    var account: Pubkey.Account?
}
