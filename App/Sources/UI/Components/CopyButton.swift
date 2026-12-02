import Accessibility
import SwiftUI
import UIKit

/// A button that copies text and briefly shows that it's copied.
struct CopyButton: View {
    private static let confirmationDuration = Duration.seconds(2)
    private static let sensitiveLifetime = Duration.seconds(60)
    private static let copied = LocalizedStringResource("Copied", comment: "Button title after its text is copied.")

    @Environment(\.canDisplaySensitiveContent) private var canDisplaySensitiveContent
    @State private var copiedUntil: ContinuousClock.Instant?
    private let title: LocalizedStringResource
    private let text: String
    private let isSensitive: Bool

    /// Creates a copy button.
    ///
    /// - Parameters:
    ///   - title: The title that the button shows while it isn't confirming a copy.
    ///   - text: The text to copy.
    ///   - isSensitive: Whether the text stays on this device only, leaves the pasteboard after a minute, and can be
    ///     copied only while sensitive content can show.
    init(_ title: LocalizedStringResource, text: String, isSensitive: Bool) {
        self.title = title
        self.text = text
        self.isSensitive = isSensitive
    }

    var body: some View {
        Button(action: copy) {
            Label {
                Text(copiedUntil == nil ? title : Self.copied)
                    .contentTransition(.opacity)
            } icon: {
                Image(systemName: copiedUntil == nil ? "document.on.document" : "checkmark")
                    .contentTransition(.symbolEffect(.replace))
            }
        }
        .disabled(isSensitive && !canDisplaySensitiveContent)
        .sensoryFeedback(.success, trigger: copiedUntil) { _, copiedUntil in copiedUntil != nil }
        .task(id: copiedUntil) { await resetAfterConfirmation() }
    }

    /// Copies the text and confirms the copy.
    private func copy() {
        if isSensitive {
            UIPasteboard.general.setString(text, expiringAfter: Self.sensitiveLifetime)
        } else {
            UIPasteboard.general.string = text
        }
        withAnimation { copiedUntil = ContinuousClock.now + Self.confirmationDuration }
        AccessibilityNotification.Announcement(String(localized: Self.copied)).post()
    }

    /// Waits until the confirmation ends, then resets the button.
    private func resetAfterConfirmation() async {
        guard let copiedUntil else { return }
        do {
            try await Task.sleep(until: copiedUntil)
            withAnimation { self.copiedUntil = nil }
        } catch {
        }
    }
}

#Preview {
    Form {
        CopyButton("Copy", text: "3vQB7dXwKz9mN4pRtY8sLhJ2cFgA6eUqW5oPiZrT1bVnMxCyDkEa", isSensitive: false)
    }
}
