public import Foundation

/// An exchange-rate provider that keeps another provider's rates for a set time.
public actor CachingExchangeRateProvider<C: Clock>: ExchangeRateProviding where C.Duration == Duration {
    private let provider: any ExchangeRateProviding
    private let lifetime: Duration
    private let clock: C
    private var kept: [String: (rates: [String: Decimal], expiry: C.Instant)] = [:]

    /// Creates a provider that keeps another provider's rates.
    ///
    /// - Parameters:
    ///   - provider: The provider of the rates to keep.
    ///   - lifetime: How long each currency's rates are kept.
    public init(provider: any ExchangeRateProviding, lifetime: Duration) where C == ContinuousClock {
        self.init(provider: provider, lifetime: lifetime, clock: ContinuousClock())
    }

    /// Creates a provider that keeps another provider's rates, with an injected clock.
    ///
    /// - Parameters:
    ///   - provider: The provider of the rates to keep.
    ///   - lifetime: How long each currency's rates are kept.
    ///   - clock: The clock that measures the lifetime.
    init(provider: any ExchangeRateProviding, lifetime: Duration, clock: C) {
        self.provider = provider
        self.lifetime = lifetime
        self.clock = clock
    }

    public func rates(from currency: String) async throws -> [String: Decimal] {
        if let kept = kept[currency], clock.now < kept.expiry { return kept.rates }
        let rates = try await provider.rates(from: currency)
        kept[currency] = (rates, clock.now.advanced(by: lifetime))
        return rates
    }
}
