import SwiftUI

/// A section that links to an asset's open codes, with their count.
struct RedeemCodesSection: View {
    /// The number of open codes.
    let count: Int

    var body: some View {
        Section {
            NavigationLink(value: RedeemCodeRoute.codes) {
                LabeledContent {
                    Text(count, format: .number)
                } label: {
                    Label {
                        Text("Cash Codes")
                    } icon: {
                        Image(systemName: "qrcode")
                            .foregroundStyle(.primary)
                    }
                }
            }
            .lineLimit(1)
        }
    }
}
