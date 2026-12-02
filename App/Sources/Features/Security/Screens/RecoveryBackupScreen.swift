import SwiftUI
import Wallet

/// Shows a wallet's recovery backup, or explains that it isn't on this device.
struct RecoveryBackupScreen: View {
    @Environment(\.canDisplaySensitiveContent) private var canDisplaySensitiveContent
    let display: RecoveryDisplay
    let coordinator: SecurityCoordinator

    var body: some View {
        Group {
            switch display {
            case .backup(let backup):
                Form {
                    Section {
                        RecoveryWords(phrase: backup.phrase)
                        CopyButton(LocalizedStringResource("Copy Words", comment: "Button that copies the recovery words."),
                                   text: backup.phrase.text, isSensitive: true)
                    } header: {
                        Text("Recovery Words")
                    } footer: {
                        Text("Never share these words. Anyone with them can control your wallet.")
                    }

                    Section {
                        if !backup.passphrase.isEmpty {
                            LabeledContent("BIP-39 Passphrase") {
                                (canDisplaySensitiveContent ? Text(backup.passphrase, format: .passphrase) : Text("Hidden"))
                                    .accessibilityLabel(canDisplaySensitiveContent ? Text(backup.passphrase, format: .spokenPassphrase) : Text("Hidden"))
                                    .privacySensitive()
                            }
                        }
                        LabeledContent("Account Path") {
                            Text(verbatim: backup.path.description)
                        }
                    } footer: {
                        Text("You need these details with your words to restore this wallet.")
                    }
                }
            case .unavailable:
                UnavailableScreen(title: "Recovery Phrase Unavailable",
                                  message: "This device no longer has this wallet's recovery phrase. Reset the app and import your written backup.",
                                  systemImage: "key.slash") {
                    Button("Reset App", role: .destructive) { coordinator.startReset(.recoveryUnavailable) }
                        .buttonStyle(.destructive)
                }
            }
        }
        .navigationTitle("Recovery Phrase")
        .toolbarTitleDisplayMode(.inline)
    }
}
