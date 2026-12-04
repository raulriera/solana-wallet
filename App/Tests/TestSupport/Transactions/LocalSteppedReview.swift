import Foundation
import Transactions
@testable import RPC
@testable import Pubkey

@MainActor
struct SteppedProposal: TransactionProposal {
    @MainActor
    final class Simulations {
        var count = 0
        var prepareCount = 0
        var onPrepare: (@MainActor () -> Void)?
    }

    typealias Review = PaymentProposal.Review
    typealias Error = SendError

    let payment: PaymentProposal
    let followingTransactions: [Int]
    let failingSimulations: [Int: any Swift.Error]
    let needsApproval: Bool
    let simulations = Simulations()

    func prepare(from account: Pubkey.Account, on network: Network) async throws {
        simulations.prepareCount += 1
        simulations.onPrepare?()
    }

    func simulate(_ preparation: Void, with coordinator: any TransactionCoordinating, from account: Pubkey.Account)
        async throws -> ProposedTransaction<Review> {
        defer { simulations.count += 1 }
        if let error = failingSimulations[simulations.count] { throw error }
        let proposed = try await payment.simulate((), with: coordinator, from: account)
        let following = followingTransactions[min(simulations.count, followingTransactions.endIndex - 1)]
        let review = Review(networkFee: proposed.review.networkFee * UInt64(following + 1),
                            accountDeposit: proposed.review.accountDeposit, transferFee: proposed.review.transferFee)
        return ProposedTransaction(simulation: proposed.simulation, review: review, kind: proposed.kind,
                                   settling: proposed.settling, followingTransactions: following)
    }

    func needsApproval(of review: Review?) -> Bool { needsApproval }
}

@MainActor
struct LocalSteppedReview {
    let model: TransactionReviewModel<SteppedProposal>
    let recovery: SigningRecoveryStore
    let transactions: TransactionStore
    let sent: HTTPResponses
    let sockets: SocketSequence
    let clock = ManualClock()

    init(followingTransactions: [Int], failingSimulations: [Int: any Swift.Error] = [:],
         statuses: [GetSignatureStatuses.Response], height: UInt64 = 500,
         sockets: SocketSequence = SocketSequence(), needsApproval: Bool = true) throws {
        let payment = try LocalPaymentReview(statuses: statuses, height: height, sockets: sockets)
        recovery = payment.recovery
        transactions = payment.transactions
        sent = payment.sent
        self.sockets = payment.sockets
        model = try TransactionReviewModel(
            SteppedProposal(payment: payment.model.proposal, followingTransactions: followingTransactions,
                            failingSimulations: failingSimulations, needsApproval: needsApproval),
            from: payment.account, on: .devnet, transactions: transactions, clock: clock
        )
    }
}
