import RPC
import SwiftUI

/// Runs and shows a transaction's review and replaces it with the result once the transaction settles, keeping the
/// person on the screen from the moment the transaction is sent, or from the start for a review that needs no approval.
struct TransactionReviewScreen<ReviewScreen: TransactionReviewContent, ResultScreen: TransactionResultContent>: View
    where ResultScreen.Proposal == ReviewScreen.Proposal {
    let review: TransactionReviewModel<ReviewScreen.Proposal>
    /// The outcome on screen, which follows the review's outcome with an animation.
    @State private var shownOutcome: TransactionOutcome?
    /// Where a takeover over the result grows from and lands.
    @State private var takeoverAnchors = TakeoverAnchors()

    var body: some View {
        let canLeave = !review.isSent && review.needsApproval
        ZStack {
            if let outcome = shownOutcome {
                ResultScreen(review: review, outcome: outcome)
                    .transition(.opacity)
            } else {
                ReviewScreen(review: review)
                    .transition(.opacity)
            }
        }
        .environment(takeoverAnchors)
        .navigationBarBackButtonHidden(!canLeave)
        .interactiveDismissDisabled(!canLeave)
        .transactionReviewLifecycle(of: review)
        .onChange(of: review.outcome, initial: true) { _, outcome in
            withAnimation { shownOutcome = outcome }
        }
    }
}
