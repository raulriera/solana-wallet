import Privacy
import SwiftUI
import Transactions

/// Shows a redeem that needs no approval as processing, or what a redeem that also turns private balances on, or a
/// take-back, moves into the private balance, for approval.
///
/// A processing redeem closes when its error closes without another attempt.
struct RedeemCodeReviewScreen: TransactionReviewContent {
    @Environment(\.dismiss) private var dismiss
    let review: TransactionReviewModel<RedeemCodeProposal>

    var body: some View {
        let received = review.review
        let isRedeem = if case .code = review.proposal.source { true } else { false }
        let isProcessing = !review.needsApproval
        Form {
            if isProcessing {
                Section {
                    TitleCardContent(title: "Redeeming Code", message: "Moving the code to your private balance.") {
                        Image(systemName: "shield.fill")
                            .symbolEffect(.breathe)
                            .takeoverAnchor(\.source)
                    }
                }
            } else {
                if let received {
                    let asset = received.asset.displayAsset
                    Section {
                        ReviewAmount(sent: TokenAmount(amount: received.amount, of: asset), asset: asset)
                    }
                    .listRowBackground(Color.clear)
                }

                Section {
                    LabeledContent("From") { Text("Cash Code") }
                    LabeledContent("To") { Text("Private Balance") }
                    LabeledContent("Fees") {
                        Text("Paid by the code",
                             comment: "The fees of redeeming a Cash Code, which the code's own SOL pays.")
                    }
                    if let leftoverLamports = received?.leftoverLamports.nonZero {
                        CostRow(title: LocalizedStringResource("Leftover", comment: "Row in a Cash Code's redeem review: the code's SOL that remains after its fees."),
                                lamports: leftoverLamports)
                    }
                } footer: {
                    if received?.turnsOn == true {
                        Text("Also turns on private balances.",
                             comment: "Footer under a Cash Code's redeem when it also turns private balances on for the account.")
                    }
                }

                Section {
                    Button(action: review.approve) {
                        PendingLabel(title: isRedeem ? "Redeem" : "Cancel Code",
                                     isPending: review.attempt != nil || review.isSending)
                    }
                    .lineLimit(1)
                    .disabled(!review.canApprove)
                    .takeoverAnchor(\.source)
                }
            }
        }
        .monospacedDigit()
        .animation(.default, value: review.review)
        .navigationTitle(isProcessing ? "Redeeming Code" : "Review")
        .toolbarTitleDisplayMode(.inline)
        .onChange(of: review.canApprove, initial: true) { _, canApprove in
            if canApprove, isProcessing { review.approve() }
        }
        .onChange(of: review.error) { previous, error in
            if isProcessing, previous != nil, error == nil, review.attempt == nil { dismiss() }
        }
    }
}
