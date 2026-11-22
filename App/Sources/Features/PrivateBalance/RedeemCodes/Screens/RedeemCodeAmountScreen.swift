import SwiftUI
import Transactions

/// Shows the keypad of a new code's amount, and pushes its review.
struct RedeemCodeAmountScreen: View {
    @Environment(PrivateBalanceStore.self) private var privateBalances
    @State private var presentedReview: TransactionReviewModel<RedeemCodeProposal>?
    /// The error that kept a review from starting.
    @State private var reviewError: PrivateBalanceError?
    let send: RedeemCodeSend

    var body: some View {
        PaymentAmountScreen(payment: send.payment, title: "Cash Code") {
            Button("Review", action: openReview)
                .buttonStyle(.secondary)
                .keyboardShortcut(.defaultAction)
                .disabled(!send.payment.canSend)
        }
        .navigationDestination(item: $presentedReview) { review in
            TransactionReviewScreen<RedeemCodeCreationReviewScreen, RedeemCodeResultScreen>(review: review)
        }
        .alert(error: $reviewError)
    }

    /// Opens and prepares the review of the typed amount, unless one shows or the amount can't be sent.
    private func openReview() {
        guard presentedReview == nil, let sent = send.payment.sent else { return }
        do {
            let review = try privateBalances.codeReview(.create(sent.amount, of: send.privateAsset), for: send.account,
                                                        on: send.network)
            review.prepareReview()
            presentedReview = review
        } catch {
            reviewError = .preparationFailed
        }
    }
}
