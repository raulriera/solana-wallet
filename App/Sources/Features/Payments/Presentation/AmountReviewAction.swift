import SwiftUI

/// Opens the review of a typed amount.
struct AmountReviewAction<Amount: ReviewableAmount> {
    let amount: Amount
    /// The review that shows, or `nil` when none shows.
    let presented: Binding<TransactionReviewModel<Amount.Proposal>?>
    /// The error that kept a review from starting.
    let error: Binding<Amount.Proposal.Error?>

    /// Opens and prepares a review of the typed amount, unless one shows or the amount can't be sent.
    func callAsFunction() {
        guard presented.wrappedValue == nil, amount.payment.canSend else { return }
        do {
            let model = try amount.review()
            model.prepareReview()
            presented.wrappedValue = model
        } catch {
            self.error.wrappedValue = .preparationFailed
        }
    }
}
