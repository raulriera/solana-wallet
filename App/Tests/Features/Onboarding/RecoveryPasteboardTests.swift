import Testing
import UIKit
import Wallet
@testable import widgets

@MainActor
struct RecoveryPasteboardTests {
    @Test(arguments: [(Duration.seconds(60), ThrowawayWallet.words as String?), (.zero, nil)])
    func `Copied words stay in order with single spaces only within the lifetime`(lifetime: Duration,
                                                                                  pasted: String?) throws {
        try UIPasteboard.withTemporary { pasteboard in
            RecoveryPasteboard(pasteboard: pasteboard, lifetime: lifetime)
                .copy(try RecoveryPhrase(ThrowawayWallet.words))

            #expect(pasteboard.string == pasted)
        }
    }
}
