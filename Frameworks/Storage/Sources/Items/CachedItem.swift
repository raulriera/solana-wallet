import Dispatch
import Synchronization

/// A saved value that reads its item once and then answers reads from memory, for an item that nothing else writes.
final class CachedItem<Item: BlockingValueStoring>: BlockingValueStoring {
    typealias Value = Item.Value

    private let item: Item
    /// The item's value, or `nil` before the first read.
    private let cached = Mutex<Item.Value??>(nil)

    /// Creates a cached storage of an item's value, without reading it.
    ///
    /// - Parameter item: The item that keeps the value.
    init(_ item: Item) {
        self.item = item
    }

    static var queue: DispatchQueue { Item.queue }

    func read() throws -> Item.Value? {
        if let value = cached.withLock({ $0 }) { return value }
        let value = try item.read()
        cached.withLock { $0 = .some(value) }
        return value
    }

    func write(_ value: Item.Value) throws {
        try item.write(value)
        cached.withLock { $0 = .some(value) }
    }

    func remove() throws {
        try item.remove()
        cached.withLock { $0 = .some(nil) }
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
