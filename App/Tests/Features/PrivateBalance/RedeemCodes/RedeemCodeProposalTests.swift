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
    private static let lacksFunds = SimulateTransaction.Value.failure(
        TransactionError(name: "InsufficientFundsForFee", details: nil),
        logs: [],
        fee: networkFee
    )

    @Test(arguments: [UInt64(0), RedeemCodeFixtures.treeFee])
    func `Reviewing a new code shows its fees and the redeem fees it holds`(privacyFee: UInt64) async throws {
        let model = try await Self.local(.creation, privacyFee: privacyFee).model

        try await model.runReview()

        let review = try #require(model.review)
        guard case .creation(_, _, let networkFee, let shownPrivacyFee, let redeemFees) = review else {
            Issue.record("Expected a new code's review")
            return
        }
        #expect(networkFee == Self.networkFee)
        #expect(shownPrivacyFee == privacyFee.nonZero)
        #expect(redeemFees == RedeemCodeFixtures.reserve)
        #expect(model.error == nil)
    }

    @Test
    func `A new code of a token fails before any request`() async throws {
        let account = try await PrivateBalanceFixtures.account()
        let responses = try RedeemCodeFixtures.responses(accounts: [:], deposits: [])
        let balances = PrivateBalances.inMemory(
            keys: StoredValue(),
            notes: StoredValue(),
            recovery: try PrivateBalanceFixtures.recoveryStore(),
            responses: responses
        )
        let proposal = RedeemCodeProposal(
            action: .create(Self.codeLamports, of: .token(.devnetUSDC), from: .privateBalance),
            balances: balances
        )

        await #expect(throws: widgets.PrivateBalanceError.preparationFailed) {
            _ = try await proposal.prepare(from: account, on: .devnet)
        }
        #expect(await responses.requests.isEmpty)
    }

    @Test(arguments: [true, false])
    func `A code from the public balance or a redeem turns private balances on first`(isRedeem: Bool) async throws {
        let account = try await PrivateBalanceFixtures.account()
        let oneTime = try await PrivateBalanceFixtures.keys(for: account).oneTimeAccount(at: 9)
        let keys = StoredValue<PrivateBalances.Keys>()
        let balances = PrivateBalances.inMemory(
            keys: keys,
            notes: StoredValue(),
            recovery: try PrivateBalanceFixtures.recoveryStore(),
            responses: try RedeemCodeFixtures.responses(
                accounts: [oneTime.address: RedeemCodeFixtures.systemAccount(lamports: RedeemCodeFixtures.reserve)],
                deposits: [try RedeemCodeFixtures.deposit(Self.codeLamports, to: oneTime, leafIndex: 3)]
            )
        )
        let action: RedeemCodeProposal.Action =
            isRedeem
            ? .redeem(try RedeemCode(secret: oneTime.secret, network: .devnet))
            : .create(Self.codeLamports, of: .nativeSOL, from: .publicBalance)

        let prepared = try await RedeemCodeProposal(action: action, balances: balances)
            .prepare(from: account, on: .devnet)

        #expect(prepared.registers == isRedeem)
        #expect(await keys.value?[account.address.value] != nil)
    }

    @Test(arguments: [Code.redeem, .takeBack])
    func `Reviewing a redeem or take-back shows what reaches the private balance`(code: Code) async throws {
        let model = try await Self.local(code).model

        try await model.runReview()

        let received = Self.codeLamports + RedeemCodeFixtures.reserve - RedeemCodeFixtures.treeFee - Self.networkFee
        #expect(model.review == .redemption(received: received, turnsOn: false))
        #expect(model.error == nil)
    }

    @Test(
        arguments: zip(
            [Code.creation, .redeem],
            [widgets.PrivateBalanceError.insufficientPublicBalanceForFees, .codeUnderfunded]
        )
    )
    func `A simulation without enough SOL names who lacks it`(
        code: Code,
        error: widgets.PrivateBalanceError
    ) async throws {
        let model = try await Self.local(code, simulation: Self.lacksFunds).model

        model.prepareReview()
        await model.run(model.attempt)

        #expect(model.error == error)
        #expect(model.review == nil)
    }

    @Test(arguments: zip([Code.creation, .redeem], [TransactionRecord.Kind.codeCreation, .codeRedemption]))
    func `Approving records a code transaction`(code: Code, kind: TransactionRecord.Kind) async throws {
        let local = try await Self.local(code, statuses: [.status(.finalized)])
        try await local.model.runReview()

        let record = try await local.model.runApproval()

        #expect(record.kind == kind)
        #expect(try await local.transactions.watch(record.id, for: record.key) == .succeeded)
        await local.sockets.waitUntilClosed()
    }

    private struct LocalCode {
        let model: TransactionReviewModel<RedeemCodeProposal>
        let transactions: TransactionStore
        let sockets: SocketSequence
    }

    private static func local(
        _ code: Code,
        privacyFee: UInt64 = 0,
        simulation: SimulateTransaction.Value? = nil,
        statuses: [GetSignatureStatuses.Response] = []
    ) async throws -> LocalCode {
        let account = try await PrivateBalanceFixtures.account()
        let keys = try await PrivateBalanceFixtures.keys(for: account)
        let shielded = try keys.shieldedAccount(for: account.address)
        let oneTime = try keys.oneTimeAccount(at: 1)
        let id = PrivateBalances.noteID(of: account, on: .devnet)
        let record = RedeemCodeRecord(
            index: 1,
            amount: codeLamports,
            reserve: RedeemCodeFixtures.reserve,
            created: Date(timeIntervalSince1970: 0),
            fundingSignature: "funding"
        )
        let accounts = [
            oneTime.address: RedeemCodeFixtures.systemAccount(lamports: RedeemCodeFixtures.reserve),
            try RedeemCodeFixtures.recordAddress(of: account):
                try PrivateBalanceFixtures.registryRecord(publishing: shielded),
        ]
        let deposits = [
            try PrivateBalanceFixtures.deposit(privateLamports, to: shielded, leafIndex: 1, of: .nativeSOL),
            try RedeemCodeFixtures.deposit(codeLamports, to: oneTime, leafIndex: 3),
        ]
        let action: RedeemCodeProposal.Action =
            switch code {
            case .creation: .create(codeLamports, of: .nativeSOL, from: .privateBalance)
            case .redeem: .redeem(try RedeemCode(secret: oneTime.secret, network: .devnet))
            case .takeBack: .takeBack(index: 1)
            }
        let proposal = {
            RedeemCodeProposal(
                action: action,
                balances: PrivateBalances.inMemory(
                    keys: StoredValue([account.address.value: keys]),
                    notes: StoredValue([id: NoteSyncState()]),
                    codes: StoredValue([id: RedeemCodeLedger(records: [record], isDiscovered: true)]),
                    recovery: try PrivateBalanceFixtures.recoveryStore(),
                    responses: try RedeemCodeFixtures.responses(accounts: accounts, deposits: deposits)
                )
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
            recovery: SigningRecoveryStore(recovery: PrivateBalanceFixtures.recovery()),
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
