import Foundation
import Privacy
import Testing
import Transactions
import Wallet
@testable import RPC
@testable import widgets

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct RedeemCodeProposalTests {
    enum Code: Sendable {
        case creation
        case redeem
        case takeBack
    }

    private static let publicLamports = LocalBalanceMove.publicLamports
    private static let privateLamports: UInt64 = 5_000_000
    private static let codeLamports: UInt64 = 1_000
    private static let networkFee = LocalBalanceMove.networkFee
    private static let lacksFunds = SimulateTransaction.Value.failure(.insufficientFundsForFee, fee: networkFee)

    @Test(arguments: [(UInt64(0), UInt64?.none), (RedeemCodeFixtures.treeFee, RedeemCodeFixtures.treeFee)])
    func `Reviewing a new code shows its fees and the redeem fees it holds`(privacyFee: UInt64,
                                                                           shownPrivacyFee: UInt64?) async throws {
        let model = try await Self.newCode(of: .nativeSOL, privacyFee: privacyFee).model

        try await model.runReview()

        let review = try #require(model.review)
        #expect(review.networkFee == Self.networkFee)
        #expect(review.privacyFee == shownPrivacyFee)
        #expect(review.newCode.reserve == RedeemCodeFixtures.reserve)
        #expect(model.error == nil)
    }

    @Test
    func `A redeem turns private balances on first`() async throws {
        let account = try await PrivateBalanceFixtures.account()
        let oneTime = try await PrivateBalanceFixtures.keys(for: account).oneTimeAccount(at: 9)
        let keys = StoredValue<PrivateBalances.Keys>()
        let balances = PrivateBalances.inMemory(
            keys: keys,
            notes: StoredValue(),
            recovery: try PrivateBalanceFixtures.recoveryStore(),
            responses: try RedeemCodeFixtures.responses(
                accounts: [oneTime.address: AccountReplies.systemAccount(lamports: RedeemCodeFixtures.reserve)],
                deposits: [try RedeemCodeFixtures.deposit(Self.codeLamports, to: oneTime, leafIndex: 3)]
            )
        )
        let prepared = try await RedeemCodeProposal(
            source: .code(try RedeemCode(secret: oneTime.secret, network: .devnet)),
            balances: balances
        ).prepare(from: account, on: .devnet)

        #expect(prepared.registers)
        #expect(await keys.value?[account.address.value] != nil)
    }

    @Test
    func `A redeem whose turn-on the person cancels says that private balances are off`() async throws {
        let account = try await PrivateBalanceFixtures.account()
        let secret = try await PrivateBalanceFixtures.keys(for: account).oneTimeAccount(at: 9).secret
        let balances = PrivateBalances.inMemory(keys: StoredValue(), notes: StoredValue(),
                                                recovery: SecurityRecoveryStore(readError: CancellationError()),
                                                responses: HTTPResponses.privateNotes())

        await #expect(throws: widgets.PrivateBalanceError.turnedOff) {
            try await RedeemCodeProposal(source: .code(try RedeemCode(secret: secret, network: .devnet)),
                                         balances: balances)
                .prepare(from: account, on: .devnet)
        }
    }

    @Test(arguments: [Code.redeem, .takeBack])
    func `Reviewing a redeem or take-back shows what reaches the private balance`(code: Code) async throws {
        let model = try await Self.redemption(code, of: .nativeSOL).model

        try await model.runReview()

        let received = Self.codeLamports + RedeemCodeFixtures.reserve - RedeemCodeFixtures.treeFee - Self.networkFee
        #expect(model.review == .init(asset: .nativeSOL, amount: received, leftoverLamports: 0, turnsOn: false))
        #expect(model.error == nil)
    }

    @Test(arguments: [
        (Code.redeem, Bool?.none, false), (.redeem, false, false), (.redeem, true, true), (.takeBack, false, true),
    ])
    func `Only a redeem that doesn't turn private balances on needs no approval`(
        code: Code, turnsOn: Bool?, needsApproval: Bool
    ) async throws {
        let account = try await PrivateBalanceFixtures.account()
        let secret = try await PrivateBalanceFixtures.keys(for: account).oneTimeAccount(at: 1).secret
        let proposal = RedeemCodeProposal(
            source: code == .takeBack ? .ownCode(index: 1) : .code(try RedeemCode(secret: secret, network: .devnet)),
            balances: PrivateBalances.inMemory(keys: StoredValue(), notes: StoredValue(),
                                               recovery: try PrivateBalanceFixtures.recoveryStore(),
                                               responses: HTTPResponses([:]))
        )
        let review = turnsOn.map {
            RedeemCodeProposal.Review(asset: .nativeSOL, amount: Self.codeLamports, leftoverLamports: 0, turnsOn: $0)
        }

        #expect(proposal.needsApproval(of: review) == needsApproval)
    }

    @Test
    func `A new code without enough public SOL for its fees says so`() async throws {
        let model = try await Self.newCode(of: .nativeSOL, simulation: Self.lacksFunds).model

        model.prepareReview()
        await model.run(model.attempt)

        #expect(model.error == .insufficientPublicBalanceForFees)
        #expect(model.review == nil)
    }

    @Test
    func `A redeem whose code can't pay its fees says so`() async throws {
        let model = try await Self.redemption(.redeem, of: .nativeSOL, simulation: Self.lacksFunds).model

        model.prepareReview()
        await model.run(model.attempt)

        #expect(model.error == .codeUnderfunded)
        #expect(model.review == nil)
    }

    @Test
    func `Approving records a new code`() async throws {
        let local = try await Self.newCode(of: .nativeSOL, statuses: [.status(.finalized)])
        try await local.model.runReview()

        let record = try await local.model.runApproval()

        #expect(record.kind == .codeCreation)
        #expect(try await local.transactions.watch(record.id, for: record.key).status == .succeeded)
        await local.sockets.waitUntilClosed()
    }

    @Test
    func `Approving records a redeem`() async throws {
        let local = try await Self.redemption(.redeem, of: .nativeSOL, statuses: [.status(.finalized)])
        try await local.model.runReview()

        let record = try await local.model.runApproval()

        #expect(record.kind == .codeRedemption)
        #expect(try await local.transactions.watch(record.id, for: record.key).status == .succeeded)
        await local.sockets.waitUntilClosed()
    }

    private struct LocalCode<Proposal: TransactionProposal> {
        let model: TransactionReviewModel<Proposal>
        let transactions: TransactionStore
        let sockets: SocketSequence
    }

    private static func newCode(
        of asset: PrivateAsset,
        privacyFee: UInt64 = 0,
        simulation: SimulateTransaction.Value? = nil,
        statuses: [GetSignatureStatuses.Response] = []
    ) async throws -> LocalCode<NewRedeemCodeProposal> {
        try await local(.creation, of: asset, privacyFee: privacyFee, simulation: simulation,
                        statuses: statuses) { balances, _ in
            NewRedeemCodeProposal(amount: codeLamports, asset: asset, balances: balances)
        }
    }

    private static func redemption(
        _ code: Code,
        of asset: PrivateAsset,
        simulation: SimulateTransaction.Value? = nil,
        statuses: [GetSignatureStatuses.Response] = []
    ) async throws -> LocalCode<RedeemCodeProposal> {
        try await local(code, of: asset, simulation: simulation, statuses: statuses) { balances, oneTime in
            let source: RedeemCodeProposal.Source =
                code == .takeBack
                ? .ownCode(index: 1) : .code(try RedeemCode(secret: oneTime.secret, network: .devnet))
            return RedeemCodeProposal(source: source, balances: balances)
        }
    }

    private static func local<Proposal: TransactionProposal>(
        _ code: Code,
        of asset: PrivateAsset,
        privacyFee: UInt64 = 0,
        simulation: SimulateTransaction.Value?,
        statuses: [GetSignatureStatuses.Response],
        proposal makeProposal: @escaping (any PrivateBalancing, OneTimeAccount) throws -> Proposal
    ) async throws -> LocalCode<Proposal> where Proposal.Preparation == PreparedPrivateTransaction {
        let account = try await PrivateBalanceFixtures.account()
        let keys = try await PrivateBalanceFixtures.keys(for: account)
        let shielded = try keys.shieldedAccount(for: account.address)
        let oneTime = try keys.oneTimeAccount(at: 1)
        let id = PrivateBalances.noteID(of: account, on: .devnet)
        let record = RedeemCodeFixtures.record(at: 1, amount: codeLamports, of: asset)
        let accounts = [
            oneTime.address: AccountReplies.systemAccount(lamports: RedeemCodeFixtures.reserve),
            try RedeemCodeFixtures.recordAddress(of: account):
                try PrivateBalanceFixtures.registryRecord(publishing: shielded),
        ]
        let deposits = [
            try PrivateBalanceFixtures.deposit(privateLamports, to: shielded, leafIndex: 1, of: asset),
            try RedeemCodeFixtures.deposit(codeLamports, to: oneTime, leafIndex: 3),
        ]
        let proposal = {
            try makeProposal(
                PrivateBalances.inMemory(
                    keys: StoredValue([account.address.value: keys]),
                    notes: StoredValue([id: NoteSyncState()]),
                    codes: StoredValue([id: RedeemCodeLedger(records: [record], isDiscovered: true)]),
                    recovery: try PrivateBalanceFixtures.recoveryStore(),
                    responses: try RedeemCodeFixtures.responses(accounts: accounts, deposits: deposits)
                ),
                oneTime
            )
        }
        var fixture = try SigningFixture()
        let simulated: SimulateTransaction.Value
        if let simulation {
            simulated = simulation
        } else {
            let prepared = try await proposal().prepare(from: account, on: .devnet)
            let (held, kept) =
                code == .creation
                ? (publicLamports, publicLamports - networkFee - privacyFee) : (RedeemCodeFixtures.reserve, 0)
            simulated = try LocalBalanceMove.success(
                of: prepared.instructions,
                paidBy: try #require(prepared.authorities.first).address,
                holding: held,
                leaving: kept,
                depositing: [:],
                fixture: fixture
            )
        }
        fixture.simulation = SimulateTransaction.Response(context: Context(slot: 402), value: simulated)
        let sockets = SocketSequence()
        let local = try LocalTransactions(
            fixture: fixture,
            recovery: SigningRecoveryStore(recovery: ThrowawayWallet.recovery()),
            statuses: statuses,
            sockets: sockets
        )
        let coordinator = local.coordinator
        let transactions = TransactionStore.inMemory { _ in coordinator }
        return LocalCode(
            model: try TransactionReviewModel(proposal(), from: account, on: .devnet, transactions: transactions),
            transactions: transactions,
            sockets: sockets
        )
    }
}
