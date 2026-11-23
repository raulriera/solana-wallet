import Privacy
import SwiftUI
import Transactions

/// Shows a new code's amount, its fees, and the redeem fees it holds, for approval.
struct RedeemCodeCreationReviewScreen: TransactionReviewContent {
    @Environment(\.palette) private var palette
    let review: TransactionReviewModel<RedeemCodeProposal>

    var body: some View {
        let (amount, asset, balance): (UInt64, Asset, PaymentModel.Balance) =
            if case .create(let amount, let asset, let balance) = review.proposal.action {
                (amount, asset.displayAsset, balance)
            } else {
                (0, .nativeSOL, .privateBalance)
            }
        let costs: (networkFee: UInt64, privacyFee: UInt64?, redeemFees: UInt64)? =
            if case .creation(let new, let networkFee, let privacyFee)? = review.review {
                (networkFee, privacyFee, new.reserve)
            } else {
                nil
            }
        Form {
            Section {
                ReviewAmount(sent: TokenAmount(amount: amount, of: asset), asset: asset)
            }
            .listRowBackground(Color.clear)

            Section {
                LabeledContent("From") { Text(balance == .privateBalance ? "Private Balance" : "Public Balance") }
                LabeledContent("To") { Text("Cash Code") }
                CostRow(title: "Network Fee", lamports: costs?.networkFee)
                if let privacyFee = costs?.privacyFee {
                    CostRow(title: "Privacy Fee", lamports: privacyFee)
                }
                CostRow(title: "Redeem Fees", lamports: costs?.redeemFees)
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
