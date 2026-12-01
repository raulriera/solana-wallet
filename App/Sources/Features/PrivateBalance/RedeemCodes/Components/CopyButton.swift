import SwiftUI
import UIKit

/// A button that copies text to this device's clipboard for a minute.
struct CopyButton: View {
    @State private var copies = 0
    let text: String

    var body: some View {
        Button(LocalizedStringResource("Copy", comment: "Button that copies the text beside it to the clipboard."),
               systemImage: "document.on.document") {
            UIPasteboard.general.setString(text, expiringAfter: .seconds(60))
            copies += 1
        }
        .sensoryFeedback(.success, trigger: copies)
    }
}

#Preview {
    Form {
        CopyButton(text: "3vQB7dXwKz9mN4pRtY8sLhJ2cFgA6eUqW5oPiZrT1bVnMxCyDkEa")
    }
}
