import RPC
import SwiftUI
import Transactions

/// Shows an open code as a QR code and as text, with ways to share, copy, and cancel it, and closes once the code is
/// redeemed or cancelled.
struct RedeemCodeScreen: View {
    @Environment(\.palette) private var palette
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
    /// The asset that the code holds.
    let asset: Asset
    /// The code that the account just created, shown until reads find it, or `nil` for a code that reads found.
    var created: OutstandingRedeemCode?

    var body: some View {
        let openCode = privateBalances.balance(for: account, on: network)?.codes?.first { $0.record.index == index }
        let shown = openCode ?? shownCode ?? created
        let amount = TokenAmount(lamports: shown?.record.amount ?? 0)
        Form {
            if let code = shown {
                let text = code.code.text
                Section {
                    QRCode(text: text)
                        .listRowBackground(Color.clear)
                } footer: {
                    Text("Created \(code.record.created, format: .relative(presentation: .named)).",
                         comment: "Footer under a Cash Code's QR code. The variable is when the code was created, such as 2 days ago.")
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(palette.secondaryText)
                }

                Section("Code") {
                    FullAddress(text: text)
                    Group {
                        ShareLink(item: text)
                        CopyButton(text: text)
                    }
                    .foregroundStyle(palette.primary)
                }

                Section {
                    Button("Cancel Code", systemImage: "trash", role: .destructive, action: cancel)
                        .labelStyle(.warning)
                } footer: {
                    Text("Returns \(amount, format: .amount(of: asset)) to your private balance.",
                         comment: "Footer under the button that cancels a Cash Code. The variable is the code's amount with its symbol, such as 0.5 SOL.")
                        .foregroundStyle(palette.secondaryText)
                }
            }
        }
        .navigationTitle(Text(amount, format: .amount(of: asset)))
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
        guard cancellation == nil else { return }
        do {
            let review = try privateBalances.codeReview(.takeBack(index: index), for: account, on: network)
            review.prepareReview()
            cancellation = review
        } catch {
            cancellationError = .preparationFailed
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
