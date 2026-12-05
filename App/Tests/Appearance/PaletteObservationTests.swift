import Observation
import Synchronization
import Testing
import Themes
@testable import Pubkey

@MainActor @Suite(.timeLimit(.minutes(1)))
struct PaletteObservationTests {
    @Test func `Reloading identical colors does not notify`() async throws {
        let fixture = try CatalogFixture()
        defer { fixture.remove() }
        let catalog = ThemeCatalog(directory: fixture.directory)
        let rendered = RenderedAppearance()
        let changed = Mutex(false)
        withObservationTracking {
            _ = rendered.palette
        } onChange: {
            changed.withLock { $0 = true }
        }

        try await rendered.load(nil, catalog: catalog)

        let notified = changed.withLock(\.self)
        #expect(!notified)
    }
}
