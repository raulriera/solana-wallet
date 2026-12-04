import Foundation
import Testing
@testable import RPC

struct CachingExchangeRateProviderTests {
    @Test
    func `Rates are downloaded again only after their lifetime`() async throws {
        let clock = ManualClock()
        let source = RateSource()
        let provider = CachingExchangeRateProvider(provider: source, lifetime: .seconds(3_600), clock: clock)

        let first = try await provider.rates(from: "EUR")
        clock.advance(to: clock.now.advanced(by: .seconds(3_599)))
        let kept = try await provider.rates(from: "EUR")
        #expect(await source.requests == ["EUR"])

        clock.advance(to: clock.now.advanced(by: .seconds(1)))
        let renewed = try await provider.rates(from: "EUR")

        #expect(first == ["EUR": 1])
        #expect(kept == first)
        #expect(renewed == ["EUR": 2])
        #expect(await source.requests == ["EUR", "EUR"])
    }

    @Test
    func `Each currency keeps its own rates`() async throws {
        let source = RateSource()
        let provider = CachingExchangeRateProvider(provider: source, lifetime: .seconds(3_600), clock: ManualClock())

        let euro = try await provider.rates(from: "EUR")
        let dollar = try await provider.rates(from: "USD")

        #expect(euro == ["EUR": 1])
        #expect(dollar == ["USD": 2])
        #expect(await source.requests == ["EUR", "USD"])
    }

    @Test
    func `A failed download isn't kept`() async throws {
        let source = RateSource(errors: [URLError(.notConnectedToInternet)])
        let provider = CachingExchangeRateProvider(provider: source, lifetime: .seconds(3_600), clock: ManualClock())

        await #expect(throws: URLError.self) { try await provider.rates(from: "EUR") }
        let recovered = try await provider.rates(from: "EUR")

        #expect(recovered == ["EUR": 2])
        #expect(await source.requests == ["EUR", "EUR"])
    }
}

private actor RateSource: ExchangeRateProviding {
    private(set) var requests: [String] = []
    private var errors: [any Error]

    init(errors: [any Error] = []) {
        self.errors = errors
    }

    func rates(from currency: String) async throws -> [String: Decimal] {
        requests.append(currency)
        if !errors.isEmpty { throw errors.removeFirst() }
        return [currency: Decimal(requests.count)]
    }
}
