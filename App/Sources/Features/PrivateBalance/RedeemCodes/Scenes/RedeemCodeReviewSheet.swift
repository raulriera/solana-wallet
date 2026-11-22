import SwiftUI

/// Presents the review of a redeem or take-back of a code, and its result.
struct RedeemCodeReviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let review: TransactionReviewModel<RedeemCodeProposal>

    var body: some View {
        NavigationStack {
            TransactionReviewScreen<RedeemCodeReviewScreen, RedeemCodeResultScreen>(review: review)
                .cancellationAction()
        }
        .limitedTextSize()
        .environment(\.dismissParentContainer, dismiss)
    }
}
