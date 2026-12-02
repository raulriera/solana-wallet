import SwiftUI

extension EnvironmentValues {
    /// Whether sensitive content, such as recovery words, can show: the scene is active and not captured.
    var canDisplaySensitiveContent: Bool { scenePhase == .active && !isSceneCaptured }
}
