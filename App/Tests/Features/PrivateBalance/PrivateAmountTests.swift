import Foundation
import Privacy
import Testing
import Transactions
@testable import widgets

@MainActor
struct PrivateAmountTests {
    @Test(arguments: [
        (BalanceMoveProposal.Direction.toPrivate, PaymentModel.Balance.publicBalance),
        (.toPublic, .privateBalance),
    ])
    func `A move types from the balance that it leaves`(
        direction: BalanceMoveProposal.Direction,
        source: PaymentModel.Balance
    ) async throws {
        let move = try await PrivateAmount.fixture(direction, of: .nativeSOL)

        #expect(move.payment.source == source)
        #expect(move.payment.quantity == 0)
    }

    @Test
    func `A review freezes the typed amount`() async throws {
        let move = try await PrivateAmount.fixture(BalanceMoveProposal.Direction.toPublic, of: .nativeSOL)
        move.payment.press(.digit(1))

        let review = try move.review()
        move.payment.press(.digit(2))

        #expect(review.proposal.direction == .toPublic)
        #expect(Decimal(review.proposal.sent) == 1)
        #expect(review.review == nil)
        #expect(review.attempt == nil)
    }

    @Test
    func `A review of an amount that can't be sent fails`() async throws {
        let move = try await PrivateAmount.fixture(BalanceMoveProposal.Direction.toPublic, of: .nativeSOL)

        #expect(throws: PrivateBalanceError.preparationFailed) { try move.review() }
    }
}
