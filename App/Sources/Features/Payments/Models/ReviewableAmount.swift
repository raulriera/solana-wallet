import Foundation

/// An amount being typed on a keypad that opens the review of a transaction.
@MainActor
protocol ReviewableAmount {
    /// The kind of transaction that the amount opens.
    associatedtype Proposal: TransactionProposal

    /// The amount being typed.
    var payment: PaymentModel { get }
    /// The keypad's title, such as Send Privately.
    var title: LocalizedStringResource { get }

    /// Creates the review of the typed amount.
    ///
    /// - Returns: The review.
    /// - Throws: ``TransactionReviewError/preparationFailed`` for an amount that can't be sent, or the error of
    ///   creating the network's transaction coordinator.
    func review() throws -> TransactionReviewModel<Proposal>
}
