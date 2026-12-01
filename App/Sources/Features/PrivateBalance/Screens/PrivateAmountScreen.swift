import SwiftUI

/// Shows the keypad of a private amount, and pushes the review that its Review button opens.
struct PrivateAmountScreen<
    Purpose: PrivateAmountPurpose,
    ReviewScreen: TransactionReviewContent,
    ResultScreen: TransactionResultContent
>: View where ReviewScreen.Proposal == Purpose.Proposal, ResultScreen.Proposal == Purpose.Proposal {
    let amount: PrivateAmount<Purpose>
    @State private var presentedReview: TransactionReviewModel<Purpose.Proposal>?
    /// The error that kept a review from starting.
    @State private var reviewError: Purpose.Proposal.Error?

    var body: some View {
        PaymentAmountScreen(payment: amount.payment, title: amount.title) {
            Button("Review") { ReviewOpening(presented: $presentedReview, error: $reviewError)(amount.review) }
                .buttonStyle(.secondary)
                .keyboardShortcut(.defaultAction)
                .disabled(!amount.payment.canSend)
        }
        .navigationDestination(item: $presentedReview) { review in
            TransactionReviewScreen<ReviewScreen, ResultScreen>(review: review)
        }
        .alert(error: $reviewError)
    }
}
