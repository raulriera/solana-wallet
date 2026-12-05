import SwiftUI

nonisolated extension EnvironmentValues {
    /// The color behind text that sits on a theme image, which is clear where no image shows.
    @Entry var textGuard = Color.clear
}
