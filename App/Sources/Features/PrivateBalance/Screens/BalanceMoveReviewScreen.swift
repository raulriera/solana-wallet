import SwiftUI
import Transactions

/// Shows a balance move's amount, recipient, balances, and fees for approval.
struct BalanceMoveReviewScreen: TransactionReviewContent {
    let review: TransactionReviewModel<BalanceMoveProposal>

    var body: some View {
        let move = review.proposal
        let costs = review.review
        Form {
            Section {
                ReviewAmount(sent: move.sent, asset: move.asset)
            }
            .listRowBackground(Color.clear)

            if case .toRecipient(let recipient, let warnings) = move.direction {
                RecipientReviewSection(recipient: recipient, warnings: warnings)
            }

            Section {
                switch move.direction {
                case .toPrivate:
                    LabeledContent("From") { Text("Public Balance") }
                    LabeledContent("To") { Text("Private Balance") }
                case .toPublic:
                    LabeledContent("From") { Text("Private Balance") }
                    LabeledContent("To") { Text("Public Balance") }
                case .toRecipient:
                    LabeledContent("From") { Text("Private Balance") }
                }
                CostRow(title: "Network Fee", lamports: costs?.networkFee)
                if let registrationFee = costs?.registrationFee {
                    CostRow(title: "Registration", lamports: registrationFee)
                }
                if let privacyFee = costs?.privacyFee {
                    CostRow(title: "Privacy Fee", lamports: privacyFee)
                }
                if let accountDeposit = costs?.accountDeposit {
                    CostRow(title: "Account Deposit", lamports: accountDeposit)
                }
            } footer: {
                if costs?.registrationFee != nil {
                    Text("A one-time fee registers this account for private balances.",
                         comment: "Footer under the registration fee of an account's first deposit into its private balance.")
                } else if costs?.privacyFee != nil, costs?.accountDeposit != nil {
                    Text("The privacy fee goes to the private balance pool. A one-time deposit opens this account's \(move.asset.displaySymbol) account and stays in it. This app takes no fee.",
                         comment: "Footer under the fees of moving a private token to the public balance, when the pool charges a privacy fee and the account has no account for the token yet. The variable is the token's symbol, such as USDC.")
                } else if costs?.accountDeposit != nil {
                    Text("A one-time deposit opens this account's \(move.asset.displaySymbol) account.",
                         comment: "Footer under the deposit that opens the account's token account when moving a private token to the public balance. The variable is the token's symbol, such as USDC.")
                } else if costs?.privacyFee != nil {
                    Text("The privacy fee goes to the private balance pool. This app takes no fee.",
                         comment: "Footer under the fees of moving a private token to the public balance or sending it to another person, when the private balance pool charges a privacy fee.")
                }
            }

            Section {
                Button(action: review.approve) {
                    PendingLabel(title: move.title, isPending: review.isSending)
                }
                .lineLimit(1)
                .disabled(!review.canApprove)
                .takeoverAnchor(\.source)
            }
        }
        .monospacedDigit()
        .animation(.default, value: costs)
        .navigationTitle("Review")
        .toolbarTitleDisplayMode(.inline)
    }
}
