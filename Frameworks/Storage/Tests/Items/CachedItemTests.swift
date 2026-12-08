import Dispatch
import Synchronization
import Testing
@testable import Storage

@Suite(.timeLimit(.minutes(1)))
struct CachedItemTests {
    @Test
    func `Loads and unchanged updates read the item once`() async throws {
        let item = CountingItem(value: "saved")
        let cached = CachedItem(item)

        #expect(try await cached.load() == "saved")
        #expect(try await cached.load() == "saved")
        try await cached.update { $0 = "saved" }

        #expect(item.state.withLock { $0.reads } == 1)
    }

    @Test
    func `A changed update writes the item, and later loads return the new value`() async throws {
        let item = CountingItem(value: "saved")
        let cached = CachedItem(item)

        try await cached.update { $0 = "changed" }

        #expect(item.state.withLock { $0.value } == "changed")
        #expect(try await cached.load() == "changed")
        #expect(item.state.withLock { $0.reads } == 1)
    }

    @Test
    func `Deleting removes the item's value, and later loads find none`() async throws {
        let item = CountingItem(value: "saved")
        let cached = CachedItem(item)
        try #require(try await cached.load() == "saved")

        try await cached.delete()

        #expect(item.state.withLock { $0.value } == nil)
        #expect(try await cached.load() == nil)
        #expect(item.state.withLock { $0.reads } == 1)
    }

    @Test
    func `Concurrent updates and loads lose no change and read the item once`() async throws {
        let item = CountingItem(value: nil)
        let cached = CachedItem(item)

        try await withThrowingTaskGroup { group in
            for _ in 0..<500 {
                group.addTask { try await cached.update { $0 = ($0 ?? "") + "x" } }
                group.addTask { _ = try await cached.load() }
            }
            try await group.waitForAll()
        }

        #expect(item.state.withLock { $0.value }?.count == 500)
        #expect(try await cached.load()?.count == 500)
        #expect(item.state.withLock { $0.reads } == 1)
    }

    @Test
    func `A read that fails is tried again`() async throws {
        let item = CountingItem(value: "saved", failsNextRead: true)
        let cached = CachedItem(item)

        await #expect(throws: FileItemError.unreadable) { try await cached.load() }

        #expect(try await cached.load() == "saved")
    }
}

private final class CountingItem: BlockingValueStoring {
    typealias Value = String

    struct State {
        var value: String?
        var failsNextRead: Bool
        var reads = 0
    }

    static let queue = DispatchSerialQueue(label: "CountingItem")

    let state: Mutex<State>

    init(value: String?, failsNextRead: Bool = false) {
        state = Mutex(State(value: value, failsNextRead: failsNextRead))
    }

    func read() throws -> String? {
        try state.withLock { state in
            state.reads += 1
            if state.failsNextRead {
                state.failsNextRead = false
                throw FileItemError.unreadable
            }
            return state.value
        }
    }

    func write(_ value: String) {
        state.withLock { $0.value = value }
    }

    func remove() {
        state.withLock { $0.value = nil }
    }
}
