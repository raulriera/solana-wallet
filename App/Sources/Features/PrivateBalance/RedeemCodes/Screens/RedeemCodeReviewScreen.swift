import Privacy
import SwiftUI
import Transactions

/// Shows what a redeem or take-back of a code moves into the private balance, for approval, and approves a redeem by
/// itself unless it also turns private balances on.
struct RedeemCodeReviewScreen: TransactionReviewContent {
    @Environment(\.palette) private var palette
    let review: TransactionReviewModel<RedeemCodeProposal>

    var body: some View {
        let received: (asset: Asset, amount: UInt64, leftoverLamports: UInt64)? =
            if case .redemption(let asset, let amount, let leftoverLamports, _)? = review.review {
                (asset.displayAsset, amount, leftoverLamports)
            } else {
                nil
            }
        let turnsOn = if case .redemption(_, _, _, turnsOn: true)? = review.review { true } else { false }
        Form {
            if let received {
                Section {
                    ReviewAmount(sent: TokenAmount(amount: received.amount, of: received.asset), asset: received.asset)
                }
                .listRowBackground(Color.clear)
            }

            Section {
                LabeledContent("From") { Text("Cash Code") }
                LabeledContent("To") { Text("Private Balance") }
                LabeledContent("Fees") {
                    Text("Paid by the code", comment: "The fees of redeeming a Cash Code, which the code's own SOL pays.")
                }
                if let leftoverLamports = received?.leftoverLamports.nonZero {
                    CostRow(title: "Leftover", lamports: leftoverLamports)
                }
            } footer: {
                if turnsOn {
                    Text("Also turns on private balances.",
                         comment: "Footer under a Cash Code's redeem when it also turns private balances on for the account.")
                        .foregroundStyle(palette.secondaryText)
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
        .onChange(of: review.canApprove, initial: true) { _, canApprove in
            guard canApprove, case .redeem = review.proposal.action, !turnsOn else { return }
            review.approve()
        }
    }

    /// The approval button's title.
    private var title: LocalizedStringResource {
        if case .takeBack = review.proposal.action { "Cancel Code" } else { "Redeem" }
    }
}
