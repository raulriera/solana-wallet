import Testing
import UIKit
import Wallet
@testable import widgets

@MainActor
struct RecoveryPasteboardTests {
    @Test
    func `Copied words keep their order separated by single spaces`() throws {
        try UIPasteboard.withTemporary { pasteboard in
            RecoveryPasteboard(pasteboard: pasteboard).copy(try RecoveryPhrase(OnboardingCoordinatorTests.phrase))

            #expect(pasteboard.string == OnboardingCoordinatorTests.phrase)
        }
    }
}
