import Privacy
import SwiftUI
import Transactions

/// Shows how a sent code transaction settled: a created code itself, or a card with the explorer link, a retry for a
/// dropped transaction, and a way to close it.
struct RedeemCodeResultScreen: TransactionResultContent {
    @Environment(\.palette) private var palette
    @Environment(\.dismissParentContainer) private var dismissParentContainer
    @Environment(TransactionStore.self) private var transactions
    @AccessibilityFocusState private var isFocused: Bool
    let review: TransactionReviewModel<RedeemCodeProposal>
    let outcome: TransactionOutcome

    var body: some View {
        if let created {
            RedeemCodeScreen(index: created.code.record.index, account: review.account, network: review.network,
                             asset: created.asset, created: created.code)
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
                    if let submission = review.submission {
                        if outcome == .dropped {
                            Button("Try Again", action: review.tryAgain)
                        }
                        Link("View in Explorer", destination: submission.explorerURL)
                    }
                    if let dismissParentContainer {
                        Button("Done") { dismissParentContainer() }
                    }
                }
                .foregroundStyle(palette.primary)
                .lineLimit(1)
            }
            .navigationTitle(card.title)
            .toolbarTitleDisplayMode(.inline)
            .onChange(of: outcome, initial: true) { isFocused = true }
        }
    }

    /// The code that a succeeded creation made, with its asset, or `nil` for any other result.
    private var created: (code: OutstandingRedeemCode, asset: Asset)? {
        guard outcome == .succeeded, case .creation(let new, _, _)? = review.review, let record = review.record,
            let settled = transactions.record(record.id, for: record.key)?.settled
        else { return nil }
        let codeRecord = RedeemCodeRecord(new, created: settled, fundingSignature: record.signature)
        return (OutstandingRedeemCode(record: codeRecord, code: new.code), new.asset.displayAsset)
    }

    /// The result's title, message, and symbol.
    private var card: (title: LocalizedStringResource, message: LocalizedStringResource, systemImage: String) {
        let action = review.proposal.action
        switch (action, outcome) {
        case (.create(_, _, .privateBalance), .failed):
            return ("Transaction Failed",
                    "The network rejected this transaction. Its network fee was paid. Nothing left your private balance.",
                    "exclamationmark.triangle.fill")
        case (.create, .failed):
            return ("Transaction Failed",
                    "The network rejected this transaction. Its network fee was paid. No code was created.",
                    "exclamationmark.triangle.fill")
        case (.create(_, _, .privateBalance), _):
            return ("Not Sent", "Nothing left your private balance.", "xmark.circle.fill")
        case (.create, _):
            return ("Not Sent", "Nothing left your public balance.", "xmark.circle.fill")
        case (_, .succeeded):
            let received: (amount: TokenAmount, asset: Asset)? =
                if case .redemption(let asset, let amount, _, _)? = review.review {
                    (TokenAmount(amount: amount, of: asset.displayAsset), asset.displayAsset)
                } else {
                    nil
                }
            let title: LocalizedStringResource =
                if case .takeBack = action { "Code Cancelled" } else { "Code Redeemed" }
            guard let received else { return (title, "", "checkmark.shield.fill") }
            return (title,
                    LocalizedStringResource("\(received.amount, format: .amount(of: received.asset)) becomes available in your private balance within a minute.",
                                            comment: "Message after a Cash Code was redeemed or cancelled. The variable is the amount with its symbol, such as 0.5 SOL."),
                    "checkmark.shield.fill")
        case (_, .failed):
            return ("Transaction Failed", "The network rejected this transaction. The code still works.",
                    "exclamationmark.triangle.fill")
        case (_, .dropped):
            return ("Not Sent", "The code still works.", "xmark.circle.fill")
        }
    }
}
