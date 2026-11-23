import SwiftUI

/// Shows the keypad of an amount, and pushes the review that its Review button opens.
struct ReviewableAmountScreen<
    Amount: ReviewableAmount,
    ReviewScreen: TransactionReviewContent,
    ResultScreen: TransactionResultContent
>: View where ReviewScreen.Proposal == Amount.Proposal, ResultScreen.Proposal == Amount.Proposal {
    let amount: Amount
    @State private var presentedReview: TransactionReviewModel<Amount.Proposal>?
    /// The error that kept a review from starting.
    @State private var reviewError: Amount.Proposal.Error?

    var body: some View {
        PaymentAmountScreen(payment: amount.payment, title: amount.title) {
            let openReview = AmountReviewAction(amount: amount, presented: $presentedReview, error: $reviewError)
            Button("Review") { openReview() }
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
