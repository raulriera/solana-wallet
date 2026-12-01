import UIKit

extension UIPasteboard {
    /// Sets the pasteboard's string on this device only, and clears it once a lifetime passes.
    ///
    /// - Parameters:
    ///   - string: The string to copy.
    ///   - lifetime: How long the string stays available to paste.
    nonisolated func setString(_ string: String, expiringAfter lifetime: Duration) {
        setObjects([string], localOnly: true, expirationDate: .now.addingTimeInterval(lifetime / .seconds(1)))
    }
}
