import SwiftUI
import Transactions

/// A payment's value in large digits over its token quantity, or the quantity alone when the token has no price.
struct ReviewAmount: View {
    @Environment(\.locale) private var locale
    let sent: TokenAmount
    let asset: Asset
    /// What the sent amount is worth, or `nil` when the asset has no price.
    var value: Decimal?
    /// The code of the currency that ``value`` is in, or `nil` without a value.
    var currencyCode: String?

    var body: some View {
        VStack(spacing: 8) {
            Text(Self.headline(sent: sent, asset: asset, value: value, currencyCode: currencyCode, locale: locale))
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
            if value != nil, currencyCode != nil {
                Text(sent, format: .amount(of: asset))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// Formats the amount that a review shows in large digits.
    ///
    /// - Parameters:
    ///   - sent: The token quantity that's sent.
    ///   - asset: The token that's sent.
    ///   - value: What the sent amount is worth, or `nil` when the asset has no price.
    ///   - currencyCode: The code of the currency that `value` is in, or `nil` without a value.
    ///   - locale: The locale whose digits and separators the amount uses.
    /// - Returns: The value when there is one, or else the token quantity.
    static func headline(sent: TokenAmount, asset: Asset, value: Decimal?, currencyCode: String?,
                         locale: Locale) -> String {
        if let value, let currencyCode {
            return value.formatted(.value(code: currencyCode).locale(locale))
        }
        return TokenAmountFormatStyle.amount(of: asset).locale(locale).format(sent)
    }
}
