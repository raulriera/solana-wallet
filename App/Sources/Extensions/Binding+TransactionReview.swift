import SwiftUI

extension Binding {
    /// Shows a new transaction review and starts preparing it, unless a review shows, or shows the error that kept it
    /// from starting.
    ///
    /// - Parameters:
    ///   - error: The error to show: the proposal's own error, or its preparation failure for any other error.
    ///   - makeReview: Creates the review.
    @MainActor
    func openReview<Proposal: TransactionProposal>(
        reportingTo error: Binding<Proposal.Error?>,
        _ makeReview: () throws -> TransactionReviewModel<Proposal>
    ) where Value == TransactionReviewModel<Proposal>? {
        guard wrappedValue == nil else { return }
        do {
            let review = try makeReview()
            review.prepareReview()
            wrappedValue = review
        } catch let thrown {
            error.wrappedValue = thrown as? Proposal.Error ?? .preparationFailed
        }
    }
}
