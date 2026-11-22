import SwiftUI

extension EnvironmentValues {
    /// The action that opens a new Cash Code, or `nil` outside Contacts or without an available private amount.
    @Entry var sendCode: RedeemCodeSendAction?
}
