import SwiftUI

/// Shows a new transaction review and starts preparing it, unless a review shows, or shows the error that kept it from
/// starting.
struct ReviewOpening<Proposal: TransactionProposal> {
    /// The review that shows, or `nil` when none shows.
    let presented: Binding<TransactionReviewModel<Proposal>?>
    /// The error that kept a review from starting.
    let error: Binding<Proposal.Error?>

    /// Creates the review and shows it, or shows the proposal's own error, or its preparation failure for any other
    /// error.
    ///
    /// - Parameter makeReview: Creates the review.
    @MainActor
    func callAsFunction(_ makeReview: () throws -> TransactionReviewModel<Proposal>) {
        guard presented.wrappedValue == nil else { return }
        do {
            let review = try makeReview()
            review.prepareReview()
            presented.wrappedValue = review
        } catch {
            self.error.wrappedValue = error as? Proposal.Error ?? .preparationFailed
        }
    }
}
