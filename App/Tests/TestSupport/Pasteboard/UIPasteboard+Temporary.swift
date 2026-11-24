import Foundation
import Testing
import UIKit

extension UIPasteboard {
    static func withTemporary(_ body: (UIPasteboard) throws -> Void) throws {
        let pasteboard = try #require(UIPasteboard(name: Name(UUID().uuidString), create: true))
        defer { remove(withName: pasteboard.name) }
        try body(pasteboard)
    }
}
