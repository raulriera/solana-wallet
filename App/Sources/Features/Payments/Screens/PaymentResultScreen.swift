import RPC
import SwiftUI

/// Shows how a sent payment settled, with a link to its explorer page, a way to retry a dropped payment, and a way to
/// start a new payment.
struct PaymentResultScreen: TransactionResultContent {
    @Environment(\.newPayment) private var newPayment
    @Environment(\.locale) private var locale
    @AccessibilityFocusState private var isFocused: Bool
    let review: TransactionReviewModel<PaymentProposal>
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
                if let newPayment {
                    Button("New Payment") { newPayment() }
                }
            }
            .lineLimit(1)
        }
        .navigationTitle(Text(verbatim: review.proposal.recipient.title))
        .toolbarTitleDisplayMode(.inline)
        .onChange(of: outcome, initial: true) { isFocused = true }
        .takeover(
            isPresented: outcome.status == .succeeded, systemImage: card.systemImage, title: card.title,
            amount: ReviewAmount.headline(
                sent: review.proposal.sent, asset: review.proposal.asset, value: review.proposal.value,
                currencyCode: review.proposal.currencyCode, locale: locale))
    }

    /// The result's symbol, title, and explanation.
    private var card: (title: LocalizedStringResource, message: LocalizedStringResource, systemImage: String) {
        let payment = review.proposal
        return switch outcome.status {
        case .pending:
            preconditionFailure("A result screen shows only a settled transaction.")
        case .succeeded:
            ("Sent",
             LocalizedStringResource("You sent \(payment.sent, format: .amount(of: payment.asset)) to \(payment.recipient.title).",
                                     comment: "Message after a payment landed. The variables are the amount with its symbol, such as 0.5 SOL, and the recipient's name or short address."),
             "checkmark.circle.fill")
        case .failed:
            ("Payment Failed",
             "The network rejected this payment. Its network fee was paid. Nothing else left your wallet.",
             "exclamationmark.triangle.fill")
        case .dropped:
            ("Not Sent", "Nothing left your wallet.", "xmark.circle.fill")
        }
    }
}
