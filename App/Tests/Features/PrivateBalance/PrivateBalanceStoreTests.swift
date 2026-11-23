import Foundation
import Portfolio
import Privacy
import Testing
import Transactions
@testable import RPC
@testable import widgets

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct PrivateBalanceStoreTests {
    nonisolated private static let twoDecimalToken = Holding(
        asset: .token(.fixture("4zMMC9srt5Ri5X14GAgXhaHii3GnPAEERYPJgZJDncDU", decimals: 2,
                                 symbol: "TWO")),
        balance: TokenAmount(amount: 5_000_000, decimals: 2),
        imageURL: nil,
        valuation: nil
    )

    @Test
    func `Windows on the same account and network share one balance`() async throws {
        let account = try await PrivateBalanceFixtures.account()
        let store = try PrivateBalanceStore.fixture(HTTPResponses.privateNotes(registry: [PrivateBalanceFixtures.unregistered]))
        let first = Task { await store.observe(account, on: .devnet) }
        defer { first.cancel() }
        try await PrivateBalanceFixtures.status(of: account, in: store, becomes: .off(isRegistered: false))
        let balance = store.balance(for: account, on: .devnet)

        await store.refresh(account, on: .devnet)

        #expect(store.balance(for: account, on: .devnet) === balance)
        #expect(store.balance(for: account, on: .mainnet) == nil)
    }

    @Test
    func `A new provider reads the observed balances again`() async throws {
        let account = try await PrivateBalanceFixtures.account()
        let record = try await PrivateBalanceFixtures.keys(for: account)
        let registry = try PrivateBalanceFixtures.registry(publishing: record.shieldedAccount(for: account.address))
        let responses = HTTPResponses.privateNotes(registry: [PrivateBalanceFixtures.unregistered, registry])
        let rpcStore = RPCStore.inMemory(selection: .helius, key: "fixture-key")
        await rpcStore.load()
        let store = try PrivateBalanceStore.fixture(responses, keys: StoredValue([account.address.value: record]),
                                                    rpcStore: rpcStore)
        let viewing = Task { await store.observe(account, on: .devnet) }
        defer { viewing.cancel() }
        try await PrivateBalanceFixtures.status(of: account, in: store, becomes: .unregistered)

        try await rpcStore.select(.solana)

        try await PrivateBalanceFixtures.status(of: account, in: store, becomes: .balance(available: 0, pending: 0, of: .nativeSOL))
    }

    @Test
    func `Overlapping refreshes share one read`() async throws {
        let account = try await PrivateBalanceFixtures.account()
        let keys = StoredValue([account.address.value: try await PrivateBalanceFixtures.keys(for: account)])
        let responses = HTTPResponses.privateNotes(registry: [PrivateBalanceFixtures.unregistered])
        let store = try PrivateBalanceStore.fixture(responses, keys: keys)

        async let first: Void = store.refresh(account, on: .devnet)
        async let second: Void = store.refresh(account, on: .devnet)
        _ = await (first, second)

        #expect(store.balance(for: account, on: .devnet)?.status == .unregistered)
        #expect(await PrivateBalanceFixtures.nonTreeAccountReads(of: responses) == 1)
    }

    @Test(arguments: [
        (PrivateBalanceFixtures.Balance.available, PrivateBalanceFixtures.solHolding, Decimal(2),
         Decimal(string: "0.001")!),
        (.availableToken, Self.twoDecimalToken, 50_000, 10_000),
    ])
    func `Moves take the balance they leave`(
        fixture: PrivateBalanceFixtures.Balance,
        holding: Holding,
        publicBalance: Decimal,
        privateBalance: Decimal
    ) async throws {
        let account = try await PrivateBalanceFixtures.account()
        let store = try await PrivateBalanceFixtures.store(holding: fixture, of: account)
        await store.refresh(account, on: .devnet)

        let deposit = store.move(.toPrivate, of: holding, for: account, on: .devnet)
        let withdrawal = store.move(.toPublic, of: holding, for: account, on: .devnet)
        let recipient = PaymentRecipient(address: try SigningFixture().transfer.accounts[1].address, name: nil)
        let send = store.move(.toRecipient(recipient, warnings: []), of: holding, for: account, on: .devnet)

        #expect(deposit?.purpose == .toPrivate)
        #expect(deposit?.payment.source == .publicBalance)
        #expect(deposit.map { Decimal($0.payment.token.balance) } == publicBalance)
        #expect(withdrawal?.purpose == .toPublic)
        #expect(withdrawal?.payment.source == .privateBalance)
        #expect(withdrawal.map { Decimal($0.payment.token.balance) } == privateBalance)
        #expect(send?.payment.source == .privateBalance)
        #expect(send.map { Decimal($0.payment.token.balance) } == privateBalance)
    }

    @Test(arguments: [
        Holding(
            asset: .token(.fixture("So11111111111111111111111111111111111111112", decimals: 9,
                                     symbol: "wSOL")),
            balance: TokenAmount(amount: 1, decimals: 9),
            imageURL: nil,
            valuation: nil
        ),
        Holding(
            asset: .nativeSOL,
            balance: TokenAmount(lamports: 1),
            otherOwner: try? Address("4Nd1mBQtrMJVYVfKf2PJy9NZUZdTAsp7D4xWLs4gDB4T"),
            imageURL: nil,
            valuation: nil
        ),
    ])
    func `No move opens for another owner's holding or a token private balances don't hold`(
        holding: Holding
    )
        async throws
    {
        let account = try await PrivateBalanceFixtures.account()
        let store = try await PrivateBalanceFixtures.store(holding: .available, of: account)
        await store.refresh(account, on: .devnet)

        #expect(store.move(.toPrivate, of: holding, for: account, on: .devnet) == nil)
    }

    @Test
    func `No withdrawal opens without available SOL`() async throws {
        let account = try await PrivateBalanceFixtures.account()
        let store = try await PrivateBalanceFixtures.store(holding: .pending, of: account)
        await store.refresh(account, on: .devnet)

        #expect(store.move(.toPublic, of: PrivateBalanceFixtures.solHolding, for: account, on: .devnet) == nil)
        #expect(store.move(.toPrivate, of: PrivateBalanceFixtures.solHolding, for: account, on: .devnet) != nil)
    }

    @Test
    func `No move opens while private balances are off or unread`() async throws {
        let account = try await PrivateBalanceFixtures.account()
        let store = try PrivateBalanceStore.fixture(HTTPResponses.privateNotes(registry: [PrivateBalanceFixtures.unregistered]))
        let unread = store.move(.toPrivate, of: PrivateBalanceFixtures.solHolding, for: account, on: .devnet)
        await store.refresh(account, on: .devnet)

        let off = store.move(.toPrivate, of: PrivateBalanceFixtures.solHolding, for: account, on: .devnet)

        #expect(unread == nil)
        #expect(off == nil)
    }

    @Test(arguments: [
        (PrivateBalanceFixtures.Balance.available, PaymentModel.Balance.privateBalance, Decimal(string: "0.001")!),
        (.unregistered, .publicBalance, Decimal(2)),
    ])
    func `A new code pays from the private balance while it has an amount, and otherwise from the public balance`(
        fixture: PrivateBalanceFixtures.Balance,
        source: PaymentModel.Balance,
        balance: Decimal
    ) async throws {
        let account = try await PrivateBalanceFixtures.account()
        let store = try await PrivateBalanceFixtures.store(holding: fixture, of: account)
        await store.refresh(account, on: .devnet)

        let code = store.newCode(of: PrivateBalanceFixtures.solHolding, for: account, on: .devnet)

        #expect(code?.purpose.source == source)
        #expect(code.map { Decimal($0.payment.token.balance) } == balance)
    }

    @Test
    func `A new code opens while private balances are off, but not unread or where the provider lacks them`()
        async throws {
        let account = try await PrivateBalanceFixtures.account()
        let off = try PrivateBalanceStore.fixture(
            HTTPResponses.privateNotes(registry: [PrivateBalanceFixtures.unregistered])
        )
        let unavailable = try PrivateBalanceStore.fixture(HTTPResponses.privateNotes(), provider: .solana)
        let unread = off.newCode(of: PrivateBalanceFixtures.solHolding, for: account, on: .devnet)
        await off.refresh(account, on: .devnet)
        await unavailable.refresh(account, on: .devnet)

        #expect(unread == nil)
        #expect(off.newCode(of: PrivateBalanceFixtures.solHolding, for: account, on: .devnet)?.purpose.source
            == .publicBalance)
        #expect(unavailable.newCode(of: PrivateBalanceFixtures.solHolding, for: account, on: .devnet) == nil)
    }

    @Test
    func `Erasing drops the read that's running`() async throws {
        let account = try await PrivateBalanceFixtures.account()
        let gate = Suspension()
        let responses = HTTPResponses.privateNotes(registry: [PrivateBalanceFixtures.unregistered], gate: gate,
                                                   heldMethod: GetMultipleAccounts.method)
        let store = try PrivateBalanceStore.fixture(responses)
        let running = Task { await store.refresh(account, on: .devnet) }
        await gate.waitUntilStarted()
        let erased = try #require(store.balance(for: account, on: .devnet))

        try await store.erase()
        gate.resume()
        await running.value

        #expect(erased.status == nil)
    }

    @Test
    func `Erasing forgets every balance`() async throws {
        let account = try await PrivateBalanceFixtures.account()
        let store = try PrivateBalanceStore.fixture(HTTPResponses.privateNotes(registry: [PrivateBalanceFixtures.unregistered]))
        await store.refresh(account, on: .devnet)
        let erased = try #require(store.balance(for: account, on: .devnet))

        try await store.erase()

        #expect(store.balance(for: account, on: .devnet) == nil)
        #expect(erased.status == nil)
    }
}
