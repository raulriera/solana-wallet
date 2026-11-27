import RPC
import SwiftUI

/// Takes a scanned, pasted, or typed Cash Code, and pushes its redeem into the account's private balance.
struct RedeemCodeEntryScreen: View {
    @Environment(PrivateBalanceStore.self) private var privateBalances
    @State private var text = ""
    /// The payload of the last QR code that the camera found.
    @State private var scanned: String?
    /// The last scanned code that started a redeem, which the camera doesn't start again.
    @State private var lastScannedCode: String?
    /// Whether the camera can scan.
    @State private var cameraAvailability = CodeScanner.availability
    @State private var redemption: TransactionReviewModel<RedeemCodeProposal>?
    /// The error that kept a redeem from starting.
    @State private var error: PrivateBalanceError?
    let account: Account
    let network: Network

    var body: some View {
        Form {
            switch cameraAvailability {
            case .available:
                Section {
                    CodeScanner(isScanning: redemption == nil && error == nil, payload: $scanned,
                                availability: $cameraAvailability)
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: 400)
                        .frame(maxWidth: .infinity)
                        .listRowInsets(EdgeInsets())
                }
            case .needsAccess:
                Section {
                    ZStack {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                        ContentUnavailableView {
                            Label {
                                Text("Scan a Cash Code")
                            } icon: {
                                EmptyView()
                            }
                        } description: {
                            Text("Use the camera to read a code's QR code.")
                        } actions: {
                            Button("Allow Camera", action: allowCamera)
                                .buttonStyle(.primary)
                        }
                        .foregroundStyle(.primary)
                    }
                    .frame(maxWidth: 400)
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets())
                }
            case .unavailable:
                EmptyView()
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
        .animation(.default, value: cameraAvailability)
        .onChange(of: scanned) { _, payload in
            guard let payload else { return }
            scanned = nil
            guard payload != lastScannedCode, (try? RedeemCode(text: payload)) != nil else { return }
            lastScannedCode = payload
            text = payload
            redeem()
        }
        .confirmationAction("Redeem", isEnabled: !code.isEmpty, action: redeem)
        .navigationDestination(item: $redemption) { review in
            TransactionReviewScreen<RedeemCodeReviewScreen, RedeemCodeResultScreen>(review: review)
                .onDisappear(perform: refreshIfOff)
        }
        .alert(error: $error)
        .navigationTitle("Redeem Cash Code")
        .toolbarTitleDisplayMode(.inline)
    }

    /// Asks the person for the camera, and shows the scanner once they allow it.
    private func allowCamera() {
        Task { cameraAvailability = await CodeScanner.requestAccess() }
    }

    /// Reads the private balance again while it shows as off.
    private func refreshIfOff() {
        guard case .off? = privateBalances.balance(for: account, on: network)?.status else { return }
        Task { await privateBalances.refresh(account, on: network) }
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
