import Privacy
import RPC
import SwiftUI
import Transactions

/// Shows how a sent redeem or take-back of a code settled, with its explorer link, a retry for a dropped one, and a way
/// to close it.
struct RedeemCodeResultScreen: TransactionResultContent {
    @Environment(\.dismissParentContainer) private var dismissParentContainer
    @AccessibilityFocusState private var isFocused: Bool
    let review: TransactionReviewModel<RedeemCodeProposal>
    let outcome: TransactionOutcome

    var body: some View {
        let card = card
        Form {
            Section {
                TitleCardContent(title: card.title, message: card.message, systemImage: card.systemImage)
                    .accessibilityElement(children: .combine)
                    .accessibilityFocused($isFocused)
            }

            Section {
                if outcome.status == .dropped {
                    Button("Try Again", action: review.tryAgain)
                }
                Link("View in Explorer", destination: outcome.explorerURL)
                if let dismissParentContainer {
                    Button("Done") { dismissParentContainer() }
                }
            }
            .lineLimit(1)
        }
        .navigationTitle(card.title)
        .toolbarTitleDisplayMode(.inline)
        .onChange(of: outcome, initial: true) { isFocused = true }
    }

    /// The result's title, message, and symbol.
    private var card: (title: LocalizedStringResource, message: LocalizedStringResource, systemImage: String) {
        switch outcome.status {
        case .pending:
            preconditionFailure("A result screen shows only a settled transaction.")
        case .succeeded:
            let title: LocalizedStringResource =
                if case .ownCode = review.proposal.source { "Code Cancelled" } else { "Code Redeemed" }
            guard let received = review.review else { return (title, "", "checkmark.shield.fill") }
            let asset = received.asset.displayAsset
            return (title,
                    LocalizedStringResource("\(TokenAmount(amount: received.amount, of: asset), format: .amount(of: asset)) becomes available in your private balance within a minute.",
                                            comment: "Message after a Cash Code was redeemed or cancelled. The variable is the amount with its symbol, such as 0.5 SOL."),
                    "checkmark.shield.fill")
        case .failed:
            return ("Transaction Failed", "The network rejected this transaction. The code still works.",
                    "exclamationmark.triangle.fill")
        case .dropped:
            let title: LocalizedStringResource =
                if case .ownCode = review.proposal.source { "Code Not Cancelled" } else { "Code Not Redeemed" }
            return (title, "The code still works.", "xmark.circle.fill")
        }
    }
}
