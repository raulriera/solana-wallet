import SwiftUI
import Transactions

/// Shows what a redeem or take-back of a code moves into the private balance, for approval.
struct RedeemCodeReviewScreen: TransactionReviewContent {
    @Environment(\.palette) private var palette
    let review: TransactionReviewModel<RedeemCodeProposal>

    var body: some View {
        let received: UInt64? = if case .redemption(let received)? = review.review { received } else { nil }
        Form {
            Section {
                ReviewAmount(sent: TokenAmount(lamports: received ?? 0), asset: .nativeSOL)
                    .redacted(reason: received == nil ? .placeholder : [])
            }
            .listRowBackground(Color.clear)

            Section {
                LabeledContent("From") { Text("Cash Code") }
                LabeledContent("To") { Text("Private Balance") }
                LabeledContent("Fees") {
                    Text("Paid by the code", comment: "The fees of redeeming a Cash Code, which the code's own SOL pays.")
                }
            }

            Section {
                Button(action: review.approve) {
                    PendingLabel(title: title, isPending: review.attempt != nil || review.isSending)
                }
                .foregroundStyle(palette.primary)
                .lineLimit(1)
                .disabled(!review.canApprove)
            }
        }
        .monospacedDigit()
        .animation(.default, value: review.review)
        .navigationTitle("Review")
        .toolbarTitleDisplayMode(.inline)
    }

    /// The approval button's title.
    private var title: LocalizedStringResource {
        if case .takeBack = review.proposal.action { "Cancel Code" } else { "Redeem" }
    }
}
