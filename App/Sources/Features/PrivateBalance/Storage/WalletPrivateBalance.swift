import Algorithms
import Foundation
import Observation
import Privacy
import RPC
import Transactions
import Wallet

/// An account's private balance on a network, with its open redeem codes, read and polled while it has observers.
@MainActor
@Observable
final class WalletPrivateBalance {
    /// The account's redeem codes that nobody has redeemed or taken back, newest first, or `nil` before the first read.
    private(set) var codes: [OutstandingRedeemCode]? {
        didSet {
            codesByAsset = Dictionary(grouping: codes ?? [], by: \.record.asset)
            if codes?.map(\.id) != oldValue?.map(\.id) { startWatchingCodes() }
        }
    }
    /// The open codes of each asset, newest first.
    private(set) var codesByAsset: [PrivateAsset: [OutstandingRedeemCode]] = [:]
    /// The last read balance, or `nil` before the first read.
    private(set) var status: PrivateBalanceStatus? {
        didSet {
            privateAssets = if case .balance(let balances)? = status { Set(balances.assets.map(\.asset)) } else { [] }
        }
    }
    /// The assets that the account holds an available or pending private amount of.
    private(set) var privateAssets: Set<Asset.ID> = []
    /// Whether the last read failed.
    private(set) var isStale = false
    /// Whether polls wait for a refresh after a failure that reading again can't fix.
    private(set) var isPollingPaused = false
    /// The quick reads left in a follow-up on pending assets.
    private(set) var followUpReadsLeft = 0

    private let account: Account
    private let network: Network
    private let balances: any PrivateBalancing
    private let transactions: TransactionStore
    private let clock: any Clock<Duration>
    /// When the last successful read started, or `nil` before one.
    @ObservationIgnored private var lastReadStarted: Date?
    /// When the last successful read of the open codes started, or `nil` before one.
    @ObservationIgnored private var lastCodeReadStarted: Date?
    /// The running read, or `nil` when none runs.
    @ObservationIgnored private var reading: Task<Void, Never>?
    private let observers = Observers()
    /// The task that restarts the poll loop after each settled private move.
    @ObservationIgnored private var watching: Task<Void, Never>?
    /// The read and poll loop.
    @ObservationIgnored private var polling: Task<Void, Never>?
    /// The watch that reads the open codes again after one of their one-time accounts changes.
    @ObservationIgnored private var codeChanges: Task<Void, Never>?

    var isFollowingUp: Bool { followUpReadsLeft > 0 }

    /// Whether the last read found private balances off, which only turning them on or another provider changes.
    private var isOff: Bool {
        if case .off? = status { true } else { false }
    }

    /// Returns the available private amount of an asset.
    ///
    /// - Parameter asset: The asset.
    /// - Returns: The available amount, in the asset's smallest unit, or `nil` when there's none.
    func available(of asset: PrivateAsset) -> UInt64? {
        guard let available = status?.balance(of: asset)?.available, available > 0 else { return nil }
        return available
    }

    /// The account's private move on the network that settled last.
    var lastSettledMove: TransactionRecord? {
        transactions.records(for: key).lazy
            .filter { $0.kind.changesPrivateBalance && !$0.outcome.isPending }
            .max { ($0.settled ?? .distantPast) < ($1.settled ?? .distantPast) }
    }

    /// The most quick reads that follow up on pending assets.
    private static let followUpReads = 10

    private static let pollInterval = Duration.seconds(30)
    private static let followUpInterval = Duration.seconds(3)

    /// Creates a balance with no status.
    ///
    /// - Parameters:
    ///   - account: The account whose balance this is.
    ///   - network: The network that the balance belongs to.
    ///   - balances: The private balances of every account.
    ///   - transactions: The transaction store.
    ///   - clock: The clock that times polls.
    init(account: Account, network: Network, balances: any PrivateBalancing, transactions: TransactionStore,
         clock: any Clock<Duration>) {
        self.account = account
        self.network = network
        self.balances = balances
        self.transactions = transactions
        self.clock = clock
    }

    /// Reads and polls the balance until the calling task is cancelled.
    func observe() async {
        await observers.observe(starting: start, ending: stop)
    }

    /// Restarts reading and polling the balance, and the watch of its open codes, while it has observers.
    func observeAgain() {
        guard !observers.isEmpty else { return }
        startPolling(reading: true)
        startWatchingCodes()
    }

    /// Reads the balance and the open codes again, or waits for the read that's running.
    func refresh() async {
        await refresh(readingCodes: true)
    }

    /// Reads the balance again when it shows a balance or no status yet, unless polling is paused.
    ///
    /// The poll reads the open codes only while they're unread or the last read failed.
    func poll() async {
        switch status {
        case .off?, .unavailable?, .unregistered?:
            return
        case .balance?, nil:
            guard !isPollingPaused else { return }
            if followUpReadsLeft > 0 { followUpReadsLeft -= 1 }
            await refresh(readingCodes: codes == nil || isStale)
        }
    }

    /// Reads the balance once the account's last private move finishes settling.
    func readAfterSettling() async {
        await transactions.load()
        if let move = lastSettledMove {
            _ = try? await transactions.watch(move.id, for: key)
        }
        await reading?.value
        guard !Task.isCancelled else { return }
        await refresh()
    }

    /// Turns private balances on for the account, then reads its balance.
    ///
    /// - Throws: `CancellationError` when the person cancels authentication, or the error of turning on or reading.
    func turnOn() async throws {
        try await balances.enable(account, on: network)
        let settled = lastSettledMove?.settled
        let started = Date.now
        do {
            receive(try await balances.refresh(account, on: network), settled: settled, started: started)
        } catch {
            isStale = true
            throw error
        }
    }

    /// Ends the poll loop and the running read, and forgets the balance.
    func erase() {
        stop()
        reading?.cancel()
        reading = nil
        lastReadStarted = nil
        lastCodeReadStarted = nil
        status = nil
        codes = nil
        isStale = false
    }

    /// Reads the balance again, or waits for the read that's running.
    ///
    /// - Parameter readingCodes: Whether the read may also read the open codes.
    private func refresh(readingCodes: Bool) async {
        guard account.path.hasPrivateBalanceKeys else { return }
        if let reading { return await reading.value }
        let read = Task {
            await self.read(readingCodes: readingCodes)
            guard !Task.isCancelled else { return }
            reading = nil
        }
        reading = read
        await read.value
    }

    private var key: TransactionRecord.Key {
        TransactionRecord.Key(account: account.id, network: network)
    }

    /// Starts the poll loop, and restarts it after each settled private move, and starts the watch of the open codes.
    private func start() {
        let transactions = transactions
        watching = Task { [weak self] in
            await transactions.load()
            for await _ in Observations({ [weak self] in self?.lastSettledMove?.id }).removeDuplicates() {
                guard let self, !Task.isCancelled else { return }
                startPolling(reading: !isOff || isStale)
            }
        }
        startWatchingCodes()
    }

    /// Restarts the loop that polls the balance after each interval.
    ///
    /// - Parameter reading: Whether the loop reads the balance once before its first interval.
    private func startPolling(reading: Bool) {
        polling?.cancel()
        polling = Task { [weak self, clock] in
            if reading { await self?.readAfterSettling() }
            while let interval = self.map({ $0.isFollowingUp ? Self.followUpInterval : Self.pollInterval }),
                  (try? await clock.sleep(for: interval)) != nil {
                await self?.poll()
            }
        }
    }

    /// Restarts the watch that reads the open codes again after one of their one-time accounts changes, while the
    /// balance has observers.
    ///
    /// The watch ends when its subscription fails, and the codes are next read with the balance.
    private func startWatchingCodes() {
        codeChanges?.cancel()
        codeChanges = nil
        guard !observers.isEmpty, codes?.isEmpty == false else { return }
        codeChanges = Task { [weak self, balances, account, network] in
            do {
                for try await _ in try await balances.codeChanges(of: account, on: network) {
                    await self?.readCodesUntilChanged()
                }
            } catch {
                return
            }
        }
    }

    /// Reads the open codes at the follow-up interval until they change or a read fails, at most ``followUpReads``
    /// times.
    private func readCodesUntilChanged() async {
        let known = codes
        for _ in 0..<Self.followUpReads {
            do {
                try await readCodes()
                guard codes == known else { return }
                try await clock.sleep(for: Self.followUpInterval)
            } catch {
                return
            }
        }
    }

    /// Ends the poll loop, the watch of the open codes, and their restarts.
    private func stop() {
        watching?.cancel()
        watching = nil
        polling?.cancel()
        polling = nil
        codeChanges?.cancel()
        codeChanges = nil
    }

    /// Reads the balance once, and marks it stale when the read fails.
    ///
    /// The read also reads the open codes when asked, except when it follows up on pending assets, unless it's the
    /// first read after a move that created or redeemed a code. A failed read of the codes counts as a failed read.
    ///
    /// - Parameter readingCodes: Whether the read may also read the open codes.
    private func read(readingCodes: Bool) async {
        let lastMove = lastSettledMove
        let settled = lastMove?.settled
        let started = Date.now
        let readsCodes = readingCodes && (!isFollowingUp
            || hasSettled(since: lastReadStarted, settled) && [.codeCreation, .codeRedemption].contains(lastMove?.kind))
        do {
            let status = try await balances.refresh(account, on: network)
            guard !Task.isCancelled else { return }
            receive(status, settled: settled, started: started)
            if readsCodes { try await readCodes() }
        } catch {
            guard !Task.isCancelled, !isStale(started) else { return }
            guard !(error is CancellationError) else {
                isPollingPaused = false
                return
            }
            isPollingPaused = (error as? RPCError)?.isRecoverable != true
            guard !(error is PrivateBalanceError) else { return }
            if status == nil {
                let saved = try? await balances.savedStatus(of: account, on: network)
                guard !Task.isCancelled, status == nil else { return }
                status = saved
            }
            isStale = true
        }
    }

    /// Reads the open codes while private balances are on, or forgets them when private balances are off or
    /// unavailable, keeping the last codes if the read started before the last successful one.
    ///
    /// - Throws: The error of reading the codes, other than private balances being off or unavailable.
    private func readCodes() async throws {
        switch status {
        case .balance?, .unregistered?: break
        case .off?, .unavailable?, nil:
            codes = nil
            return
        }
        let started = Date.now
        do {
            let codes = try await balances.outstandingCodes(of: account, on: network)
            guard !Task.isCancelled else { return }
            if let lastCodeReadStarted, started < lastCodeReadStarted { return }
            lastCodeReadStarted = started
            self.codes = codes.sorted { $0.record.created > $1.record.created }
        } catch PrivateBalanceError.turnedOff, PrivateBalanceError.unavailable {
            codes = nil
        }
    }

    /// Shows a read balance as current, resumes polling, and starts or ends a follow-up on its pending assets.
    ///
    /// - Parameters:
    ///   - status: The read balance.
    ///   - settled: When the account's last private move settled before the read, or `nil` without one.
    ///   - started: When the read started.
    private func receive(_ status: PrivateBalanceStatus, settled: Date?, started: Date) {
        guard !isStale(started) else { return }
        self.status = status
        isStale = false
        isPollingPaused = false
        let settledSinceRead = hasSettled(since: lastReadStarted, settled)
        lastReadStarted = started
        guard case .balance(let balances) = status, balances.hasPending else {
            followUpReadsLeft = 0
            return
        }
        if settledSinceRead { followUpReadsLeft = Self.followUpReads }
    }

    /// Returns whether a move settled after a read started.
    ///
    /// - Parameters:
    ///   - started: When the read started, or `nil` before one.
    ///   - settled: When the move settled, or `nil` without one.
    /// - Returns: `true` when both dates are known and the move settled after the read started.
    private func hasSettled(since started: Date?, _ settled: Date?) -> Bool {
        guard let started, let settled else { return false }
        return settled > started
    }

    /// Returns whether a read started before the last successful read.
    ///
    /// - Parameter started: When the read started.
    /// - Returns: `true` if the read started before the last successful one.
    private func isStale(_ started: Date) -> Bool {
        guard let lastReadStarted else { return false }
        return started < lastReadStarted
    }
}
