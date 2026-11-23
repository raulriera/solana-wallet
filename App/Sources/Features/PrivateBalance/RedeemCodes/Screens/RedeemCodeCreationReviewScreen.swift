import SwiftUI
import Transactions

/// Shows a new code's amount, its fees, and the redeem fees it holds, for approval.
struct RedeemCodeCreationReviewScreen: TransactionReviewContent {
    @Environment(\.palette) private var palette
    let review: TransactionReviewModel<RedeemCodeProposal>

    var body: some View {
        let amount: UInt64 = if case .create(let amount, _, _) = review.proposal.action { amount } else { 0 }
        let isPrivate = if case .create(_, _, .privateBalance) = review.proposal.action { true } else { false }
        let costs: (networkFee: UInt64, privacyFee: UInt64?, redeemFees: UInt64)? =
            if case .creation(_, _, let networkFee, let privacyFee, let redeemFees)? = review.review {
                (networkFee, privacyFee, redeemFees)
            } else {
                nil
            }
        Form {
            Section {
                ReviewAmount(sent: TokenAmount(lamports: amount), asset: .nativeSOL)
            }
            .listRowBackground(Color.clear)

            Section {
                LabeledContent("From") { Text(isPrivate ? "Private Balance" : "Public Balance") }
                LabeledContent("To") { Text("Cash Code") }
                CostRow(title: "Network Fee", lamports: costs?.networkFee)
                if let privacyFee = costs?.privacyFee {
                    CostRow(title: "Privacy Fee", lamports: privacyFee)
                }
                CostRow(title: "Redeem Fees", lamports: costs?.redeemFees)
            } footer: {
                Text("Anyone with the code can take the \(Asset.nativeSOL.displaySymbol).",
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
