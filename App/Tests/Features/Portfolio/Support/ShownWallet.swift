import Observation
import RPC
import SwiftUI
@testable import Pubkey

@MainActor
@Observable
final class ShownWallet {
    var account: Pubkey.Account
    var network: Network
    var phase: ScenePhase

    init(_ account: Pubkey.Account, on network: Network = .devnet, phase: ScenePhase = .active) {
        self.account = account
        self.network = network
        self.phase = phase
    }
}
