import Privacy
import RPC
import SwiftUI
import Transactions

/// Shows how a sent redeem or take-back of a code settled, with its explorer link, a retry for a dropped one, a way to
/// redeem another code after a redeem, and a way to close it.
struct RedeemCodeResultScreen: TransactionResultContent {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @AccessibilityFocusState private var isFocused: Bool
    let review: TransactionReviewModel<RedeemCodeProposal>
    let outcome: TransactionOutcome

    var body: some View {
        let card = card
        Form {
            Section {
                TitleCardContent(title: card.title, message: card.message) {
                    Image(systemName: card.systemImage)
                        .takeoverAnchor(\.target)
                }
                .accessibilityElement(children: .combine)
                .accessibilityFocused($isFocused)
            }

            Section {
                if outcome.status == .dropped {
                    Button("Try Again", action: review.tryAgain)
                }
                Link("View in Explorer", destination: outcome.explorerURL)
                if outcome.status == .succeeded, case .code = review.proposal.source {
                    Button("Redeem Another Code") { dismiss() }
                }
            }
            .lineLimit(1)
        }
        .navigationTitle(card.title)
        .toolbarTitleDisplayMode(.inline)
        .cancellationAction(role: .close)
        .onChange(of: outcome, initial: true) { isFocused = true }
        .takeover(isPresented: outcome.status == .succeeded, systemImage: card.systemImage, title: card.title,
                  amount: amount)
    }

    /// The received amount in large digits, or nothing before the review knows it.
    private var amount: String {
        guard let received = review.review else { return "" }
        let asset = received.asset.displayAsset
        return ReviewAmount.headline(sent: TokenAmount(amount: received.amount, of: asset), asset: asset, value: nil,
                                     currencyCode: nil, locale: locale)
    }

    /// The result's title, message, and symbol.
    private var card: (title: LocalizedStringResource, message: LocalizedStringResource, systemImage: String) {
        let isCancel = if case .ownCode = review.proposal.source { true } else { false }
        switch outcome.status {
        case .pending:
            preconditionFailure("A result screen shows only a settled transaction.")
        case .succeeded:
            let title: LocalizedStringResource = isCancel ? "Code Cancelled" : "Code Redeemed"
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
            return (isCancel ? "Code Not Cancelled" : "Code Not Redeemed", "The code still works.", "xmark.circle.fill")
        }
    }
}
