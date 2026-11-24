import Testing
import UIKit
@testable import widgets

struct UIPasteboardExpiringStringTests {
    @Test(arguments: [(Duration.seconds(60), "code" as String?), (.zero, nil)])
    func `A string is on the pasteboard only within its lifetime`(lifetime: Duration, pasted: String?) throws {
        try UIPasteboard.withTemporary { pasteboard in
            pasteboard.setString("code", expiringAfter: lifetime)

            #expect(pasteboard.string == pasted)
        }
    }
}
