import Privacy
import RPC
import SwiftUI
import Transactions

/// Shows an open code as a QR code and as text, with ways to share, copy, and cancel it, and closes once the code is
/// redeemed or cancelled.
struct RedeemCodeScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dismissParentContainer) private var dismissParentContainer
    @Environment(PrivateBalanceStore.self) private var privateBalances
    /// The last open code that showed, kept on screen after the code closes.
    @State private var shownCode: OutstandingRedeemCode?
    @State private var cancellation: TransactionReviewModel<RedeemCodeProposal>?
    /// The error that kept a cancellation's review from starting.
    @State private var cancellationError: PrivateBalanceError?
    let index: UInt32
    let account: Account
    let network: Network
    /// The code that the account just created, shown until reads find it, or `nil` for a code that reads found.
    var created: OutstandingRedeemCode?

    var body: some View {
        let openCode = privateBalances.balance(for: account, on: network)?.codes?.first { $0.record.index == index }
        let shown = openCode ?? shownCode ?? created
        Form {
            if let code = shown {
                let text = code.code.text
                let asset = code.record.asset.displayAsset
                Section {
                    QRCode(text: text)
                        .listRowBackground(Color.clear)
                } footer: {
                    Text("Created \(code.record.created, format: .relative(presentation: .named)).",
                         comment: "Footer under a Cash Code's QR code. The variable is when the code was created, such as 2 days ago.")
                        .frame(maxWidth: .infinity)
                }

                Section {
                    FullAddress(text: text)
                    Group {
                        ShareLink(item: text)
                        CopyButton(LocalizedStringResource("Copy", comment: "Button that copies the text beside it."),
                                   text: text, isSensitive: false)
                    }
                    .lineLimit(1)
                } header: {
                    Text("Code", comment: "Header over a Cash Code's text.")
                }

                Section {
                    Button("Cancel Code", systemImage: "trash", role: .destructive, action: cancel)
                        .labelStyle(.warning)
                        .lineLimit(1)
                } footer: {
                    Text("Returns \(code.record.tokenAmount, format: .amount(of: asset)) to your private balance.",
                         comment: "Footer under the button that cancels a Cash Code. The variable is the code's amount with its symbol, such as 0.5 SOL.")
                }
            }
        }
        .navigationTitle(shown.map { Text($0.record.tokenAmount, format: .amount(of: $0.record.asset.displayAsset)) }
            ?? Text(verbatim: ""))
        .toolbarTitleDisplayMode(.inline)
        .onChange(of: openCode, initial: true) { _, code in
            if let code {
                shownCode = code
            } else if cancellation == nil {
                closeIfClosed()
            }
        }
        .sheet(item: $cancellation, onDismiss: closeIfClosed) { RedeemCodeReviewSheet(review: $0) }
        .alert(error: $cancellationError)
    }

    /// Opens and prepares the review of taking the code back, unless one shows.
    private func cancel() {
        ReviewOpening(presented: $cancellation, error: $cancellationError) {
            try privateBalances.review(for: account, on: network) {
                RedeemCodeProposal(source: .ownCode(index: index), balances: $0)
            }
        }
    }

    /// Closes the screen, or the container of a code that the account just created, once reads find that the code
    /// was redeemed or cancelled.
    private func closeIfClosed() {
        let codes = privateBalances.balance(for: account, on: network)?.codes
        guard codes?.contains(where: { $0.record.index == index }) == false, created == nil || shownCode != nil else {
            return
        }
        if created != nil, let dismissParentContainer { dismissParentContainer() } else { dismiss() }
    }
}
