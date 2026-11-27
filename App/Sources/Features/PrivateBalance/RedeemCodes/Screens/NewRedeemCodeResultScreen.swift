import Privacy
import RPC
import SwiftUI
import Transactions

/// Shows a new code once its transaction succeeds, or a card with the explorer link, a retry for a dropped transaction,
/// and a way to close it.
struct NewRedeemCodeResultScreen: TransactionResultContent {
    @Environment(\.dismissParentContainer) private var dismissParentContainer
    @Environment(TransactionStore.self) private var transactions
    @AccessibilityFocusState private var isFocused: Bool
    let review: TransactionReviewModel<NewRedeemCodeProposal>
    let outcome: TransactionOutcome

    var body: some View {
        if outcome.status == .succeeded, let created {
            RedeemCodeScreen(index: created.record.index, account: review.account, network: review.network,
                             created: created)
                .confirmationAction("Done", isEnabled: dismissParentContainer != nil) { dismissParentContainer?() }
        } else {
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
    }

    /// The code that the succeeded transaction made, or `nil` before its review and settle date are known.
    private var created: OutstandingRedeemCode? {
        guard let newCode = review.review?.newCode, let record = review.record,
            let settled = transactions.record(record.id, for: record.key)?.settled
        else { return nil }
        let codeRecord = RedeemCodeRecord(newCode, created: settled, fundingSignature: outcome.signature)
        return OutstandingRedeemCode(record: codeRecord, code: newCode.code)
    }

    /// The failed or dropped result's title, message, and symbol.
    private var card: (title: LocalizedStringResource, message: LocalizedStringResource, systemImage: String) {
        switch outcome.status {
        case .pending:
            preconditionFailure("A result screen shows only a settled transaction.")
        case .failed:
            ("Transaction Failed",
             "The network rejected this transaction. Its network fee was paid. Nothing left your private balance.",
             "exclamationmark.triangle.fill")
        case .dropped, .succeeded:
            ("Not Sent", "Nothing left your private balance.", "xmark.circle.fill")
        }
    }
}
