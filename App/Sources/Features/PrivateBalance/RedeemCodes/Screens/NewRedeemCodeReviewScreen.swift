import Privacy
import SwiftUI
import Transactions

/// Shows a new code's amount, its fees, and the redeem fees it holds, for approval.
struct NewRedeemCodeReviewScreen: TransactionReviewContent {
    @Environment(\.palette) private var palette
    let review: TransactionReviewModel<NewRedeemCodeProposal>

    var body: some View {
        let proposal = review.proposal
        let asset = proposal.asset.displayAsset
        let costs = review.review
        Form {
            Section {
                ReviewAmount(sent: TokenAmount(amount: proposal.amount, of: asset), asset: asset)
            }
            .listRowBackground(Color.clear)

            Section {
                LabeledContent("From") {
                    Text(proposal.balance == .privateBalance ? "Private Balance" : "Public Balance")
                }
                LabeledContent("To") { Text("Cash Code") }
                CostRow(title: "Network Fee", lamports: costs?.networkFee)
                if let privacyFee = costs?.privacyFee {
                    CostRow(title: "Privacy Fee", lamports: privacyFee)
                }
                CostRow(title: "Redeem Fees", lamports: costs?.newCode.reserve)
            } footer: {
                Text("Anyone with the code can take the \(asset.displaySymbol).",
                     comment: "Footer under the fees of a new Cash Code. The variable is the code's token symbol, such as SOL.")
                    .foregroundStyle(palette.secondaryText)
            }

            Section {
                Button(action: review.approve) {
                    PendingLabel(title: "Create Cash Code", isPending: review.attempt != nil || review.isSending)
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
}
