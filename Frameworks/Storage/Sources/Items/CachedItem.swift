import Dispatch

/// A saved value that reads its item once and then answers reads from memory, for an item that nothing else writes.
///
/// It runs on the item's serial queue, so its work keeps its order with the item's other work.
actor CachedItem<Item: BlockingValueStoring>: ValueStoring {
    private let item: Item
    /// The item's value, or `nil` before the first read.
    private var cached: Item.Value??

    /// Creates a cached storage of an item's value, without reading it.
    ///
    /// - Parameter item: The item that keeps the value.
    init(_ item: Item) {
        self.item = item
    }

    nonisolated var unownedExecutor: UnownedSerialExecutor { Item.queue.asUnownedSerialExecutor() }

    func load() throws -> Item.Value? {
        try Task.checkCancellation()
        if let cached { return cached }
        let value = try item.read()
        cached = .some(value)
        return value
    }

    func save(_ value: Item.Value) throws {
        try Task.checkCancellation()
        try item.write(value)
        cached = .some(value)
    }

    func delete() throws {
        try Task.checkCancellation()
        try item.remove()
        cached = .some(nil)
    }

    func update<Result: Sendable>(
        _ change: @escaping @Sendable (inout Item.Value?) throws -> Result
    ) throws -> Result {
        try apply(change, to: load(), write: save, remove: delete)
    }
}

extension KeychainItem {
    /// Returns a storage that reads this item once and then answers reads from memory.
    ///
    /// Use it only for an item that nothing else writes.
    ///
    /// - Returns: The cached storage of this item's value.
    public func cached() -> some ValueStoring<Coding.Value> {
        CachedItem(self)
    }
}
