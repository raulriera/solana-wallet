import Observation
import SwiftUI
@testable import Pubkey

@MainActor
@Observable
final class ResumingScene {
    var phase: ScenePhase
    @ObservationIgnored let rpcStore = RPCStore.inMemory(key: StoredValue("fixture-key"))

    init(_ phase: ScenePhase) {
        self.phase = phase
    }
}
