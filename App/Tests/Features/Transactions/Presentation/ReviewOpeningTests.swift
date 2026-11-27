import Privacy
import SwiftUI
import Testing
import Transactions
@testable import widgets

@MainActor
struct ReviewOpeningTests {
    @MainActor
    private final class Presented {
        var presented: TransactionReviewModel<BalanceMoveProposal>?
        var error: PrivateBalanceError?
    }

    @Test func `Opening shows the review and starts preparing it`() async throws {
        let presented = Presented()
        let move = try await Self.move()
        move.payment.press(.digit(1))

        Self.opening(presented)(move.review)

        let review = try #require(presented.presented)
        #expect(review.attempt?.work == .review)
        #expect(presented.error == nil)
    }

    @Test func `Opening again replaces only a closed review`() async throws {
        let presented = Presented()
        let move = try await Self.move()
        move.payment.press(.digit(1))
        let opening = Self.opening(presented)
        opening(move.review)
        let first = try #require(presented.presented)

        opening(move.review)
        #expect(presented.presented === first)

        presented.presented = nil
        opening(move.review)

        let second = try #require(presented.presented)
        #expect(second !== first)
    }

    @Test(arguments: [
        (PrivateBalanceError.invalidCode as any Error, PrivateBalanceError.invalidCode),
        (TransactionCoordinatorError.unsupportedNetwork, .preparationFailed),
    ])
    func `A review that can't start shows its own error, or the preparation failure for another error`(
        error: any Error, shown: PrivateBalanceError
    ) {
        let presented = Presented()
        let opening = Self.opening(presented)

        opening { throw error }

        #expect(presented.presented == nil)
        #expect(presented.error == shown)
    }

    private static func move() async throws -> PrivateAmount<BalanceMoveProposal.Direction> {
        try await .fixture(.toPrivate, of: .nativeSOL, transactions: .unused)
    }

    private static func opening(_ presented: Presented) -> ReviewOpening<BalanceMoveProposal> {
        ReviewOpening(presented: Binding { presented.presented } set: { presented.presented = $0 },
                      error: Binding { presented.error } set: { presented.error = $0 })
    }
}
