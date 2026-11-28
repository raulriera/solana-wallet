import SwiftUI
import Transactions

/// A row that shows an account's monogram, its name, and its address.
struct AccountProfileRow: View {
    let name: String
    let address: Address

    var body: some View {
        Label {
            Text(name)
            ShortAddress(address: address)
        } icon: {
            Text(PaymentRecipient(address: address, name: name), format: .monogram)
                .fontWeight(.semibold)
                .monogramIcon()
        }
        .labelStyle(.subtitled)
        .foregroundStyle(.selectionAware(.primary))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    if let address = try? Address("6d8tEyrqPqVbEr6Jpuc7BEyYekeMUTyzHEwdmcAYEmtK") {
        List {
            AccountProfileRow(name: "Account 1", address: address)
        }
        .listStyle(.sidebar)
    }
}
