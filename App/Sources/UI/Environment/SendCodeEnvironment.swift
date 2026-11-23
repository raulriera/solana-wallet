import SwiftUI

extension EnvironmentValues {
    /// The action that opens a new Cash Code, or `nil` outside Contacts.
    @Entry var sendCode: RedeemCodeSendAction?
}
