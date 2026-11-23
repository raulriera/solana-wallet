import RPC
import SwiftUI

/// Takes a scanned, pasted, or typed Cash Code, and pushes its redeem into the account's private balance.
struct RedeemCodeEntryScreen: View {
    @Environment(\.palette) private var palette
    @Environment(PrivateBalanceStore.self) private var privateBalances
    @State private var text = ""
    /// The payload of the last QR code that the camera found.
    @State private var scanned: String?
    /// The last scanned code that started a redeem, which the camera doesn't start again.
    @State private var lastScannedCode: String?
    /// Whether the camera can scan.
    @State private var canScan = CodeScanner.canScan
    @State private var redemption: TransactionReviewModel<RedeemCodeProposal>?
    /// The error that kept a redeem from starting.
    @State private var error: PrivateBalanceError?
    let account: Account
    let network: Network

    var body: some View {
        Form {
            if canScan {
                Section {
                    CodeScanner(isScanning: redemption == nil && error == nil, payload: $scanned,
                                isAvailable: $canScan)
                        .aspectRatio(1, contentMode: .fit)
                        .listRowInsets(EdgeInsets())
                }
            }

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
        .animation(.default, value: canScan)
        .onChange(of: scanned) { _, payload in
            guard let payload else { return }
            scanned = nil
            guard payload != lastScannedCode, (try? RedeemCode(text: payload)) != nil else { return }
            lastScannedCode = payload
            text = payload
            redeem()
        }
        .task { canScan = await CodeScanner.requestAccess() }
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
        guard !code.isEmpty else { return }
        ReviewOpening(presented: $redemption, error: $error) {
            let source = RedeemCodeProposal.Source.code(try RedeemCode(text: code))
            return try privateBalances.review(for: account, on: network) {
                RedeemCodeProposal(source: source, balances: $0)
            }
        }
    }
}
