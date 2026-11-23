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
        #expect(review.proposal.direction == .toPrivate)
        #expect(Decimal(review.proposal.sent) == 1)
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

    @Test func `Another error shows the preparation failure`() async throws {
        let presented = Presented()
        let move = try await Self.move(transactions: .inMemory { _ in throw TransactionCoordinatorError.unsupportedNetwork })
        move.payment.press(.digit(1))

        Self.opening(presented)(move.review)

        #expect(presented.presented == nil)
        #expect(presented.error == .preparationFailed)
    }

    private static func move(transactions: TransactionStore = .unused) async throws
        -> PrivateAmount<BalanceMoveProposal.Direction> {
        try await .fixture(.toPrivate, of: .nativeSOL, transactions: transactions)
    }

    private static func opening(_ presented: Presented) -> ReviewOpening<BalanceMoveProposal> {
        ReviewOpening(presented: Binding { presented.presented } set: { presented.presented = $0 },
                      error: Binding { presented.error } set: { presented.error = $0 })
    }
}
