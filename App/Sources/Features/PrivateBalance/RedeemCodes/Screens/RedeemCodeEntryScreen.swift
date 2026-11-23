import RPC
import SwiftUI

/// Takes a pasted or typed Cash Code, and pushes its redeem into the account's private balance.
struct RedeemCodeEntryScreen: View {
    @Environment(\.palette) private var palette
    @Environment(PrivateBalanceStore.self) private var privateBalances
    @State private var text = ""
    @State private var redemption: TransactionReviewModel<RedeemCodeProposal>?
    /// The error that kept a redeem from starting.
    @State private var error: PrivateBalanceError?
    let account: Account
    let network: Network

    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    TextField("Code", text: $text)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .submitLabel(.done)
                        .onSubmit(redeem)
                    PasteButton(payloadType: String.self) { strings in
                        text = strings.first ?? ""
                        redeem()
                    }
                    .themedButtonBorder()
                }
            }
        }
        .confirmationAction("Redeem", isEnabled: !code.isEmpty, action: redeem)
        .navigationDestination(item: $redemption) { review in
            TransactionReviewScreen<RedeemCodeReviewScreen, RedeemCodeResultScreen>(review: review)
        }
        .alert(error: $error)
        .navigationTitle("Redeem Cash Code")
        .toolbarTitleDisplayMode(.inline)
    }

    /// The typed or pasted code without the whitespace around it.
    private var code: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Opens and prepares the redeem of the code, unless one shows.
    private func redeem() {
        guard redemption == nil, !code.isEmpty else { return }
        do {
            let review = try privateBalances.codeReview(.redeem(try RedeemCode(text: code)), for: account, on: network)
            review.prepareReview()
            redemption = review
        } catch let error as PrivateBalanceError {
            self.error = error
        } catch {
            self.error = .preparationFailed
        }
    }
}
