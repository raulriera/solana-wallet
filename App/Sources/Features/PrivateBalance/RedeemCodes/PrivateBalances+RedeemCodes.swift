import Algorithms
import Foundation
import Privacy
import RPC
import Storage
import Transactions
import Wallet

extension PrivateBalances {
    func outstandingCodes(of account: Account, on network: Network) async throws -> [OutstandingRedeemCode] {
        let generation = generation
        let id = Self.noteID(of: account, on: network)
        async let savedKeys = keyRecord(of: account, from: generation)
        async let savedCodes = rebuilding(\.codes, from: generation) { try await $0.load() }
        guard let client = try await client(for: network) else { throw PrivateBalanceError.unavailable }
        guard let keys = try await savedKeys else { throw PrivateBalanceError.turnedOff }
        var ledger = try await savedCodes?[id]
        var known: (statuses: [UInt32: RedeemCodeScan.Status], lamports: [UInt32: UInt64]) = ([:], [:])
        if ledger?.isDiscovered != true {
            let discovery = try await discovered(from: keys, client: client)
            known = (discovery.statuses, discovery.lamports)
            ledger = try await update(\.codes, from: generation) { entries in
                entries[id, default: RedeemCodeLedger(isDiscovered: false)].merge(discovery.ledger)
                return entries[id]
            }
            guard var reconciled = ledger else { return [] }
            let records = reconciled.records.filter { known.statuses[$0.index] == nil }
            let pending = reconciled.pending.map(\.index).filter { known.statuses[$0] == nil }
            let unread = records.map(\.index) + pending
            let readLamports = try await Self.lamports(of: try unread.map { try keys.oneTimeAddress(at: $0) },
                                                       using: client)
            let lamports = known.lamports.merging(zip(unread, readLamports)) { $1 }
            let changing = records.filter { $0.mayBeSwept(holding: lamports[$0.index]) }.map(\.index) + pending
            let read = try await RedeemCodeScan.statuses(of: changing.sorted(), from: keys, rpc: client,
                                                         indexer: client)
            let found = known.statuses.merging(read) { $1 }
            let now = Date.now
            reconciled.reconcile(with: found, lamports: lamports, at: now)
            if reconciled != ledger {
                let local = reconciled
                reconciled = try await update(\.codes, from: generation) { entries in
                    entries[id]?.reconcile(with: found, lamports: lamports, at: now)
                    return entries[id] ?? local
                }
            }
        }
        return try reconciled.records.map { record in
            OutstandingRedeemCode(record: record, code: try RedeemCode(
                secret: keys.oneTimeAccount(at: record.index).secret, network: network
            ))
        }
    }

    /// Builds the spend of the account's private balance that funds a new redeem code.
    ///
    /// - Parameters:
    ///   - amount: The amount that the code holds, in the asset's smallest unit.
    ///   - asset: The asset that the code holds.
    ///   - account: The account that creates the code, signs, and pays.
    ///   - network: The network of the account's private balance.
    ///   - client: The network's client.
    /// - Returns: The prepared spend.
    /// - Throws: A ``PrivateBalanceError``, or a validation, storage, provider, proof, or cancellation error.
    func preparedCode(holding amount: UInt64, of asset: PrivateAsset, from account: Account, on network: Network,
                      client: Client) async throws -> PreparedPrivateTransaction {
        guard amount > 0 else { throw Transactions.ValidationError.invalidAmount }
        let generation = generation
        let id = Self.noteID(of: account, on: network)
        async let synced = sharedSync(of: account, on: network)
        async let rent = ShieldedPool.registryRecordRent(using: client)
        guard let keys = try await keyRecord(of: account, from: generation) else { throw PrivateBalanceError.turnedOff }
        async let chosenIndex = heldIndex(of: id, from: keys, generation: generation, client: client)
        let request = PrivateTransactionRequest.createCode(amount, of: asset, from: .privateBalance)
        let (shielded, state, _) = try await notes(after: synced, for: request, client: client)
        guard let treeID = state.outputTreeID else { throw PrivateBalanceError.unavailable }
        async let treeFee = ShieldedPool.treeFee(of: [treeID], using: client)
        let index = try await chosenIndex
        let oneTime = try keys.oneTimeAccount(at: index)
        let new = try newCode(at: index, of: oneTime, holding: amount, of: asset, rent: try await rent,
                              treeFee: try await treeFee, network: network)
        let (neededLamports, overflow) = new.asset.lamports(moving: new.amount).addingReportingOverflow(new.reserve)
        if state.spendableAmount(of: new.asset) >= new.amount,
            overflow || state.spendableAmount(of: .nativeSOL) < neededLamports {
            throw PrivateBalanceError.insufficientBalanceForRedeemFees
        }
        let funding = PrivateSpend.Destination.fundedTransfer(try oneTime.shieldedAccount.recipient,
                                                               publicLamports: new.reserve)
        let spend = try await state.spend(new.amount, of: new.asset, to: funding, from: shielded, rpc: client,
                                          prover: client)
        return PreparedPrivateTransaction(instructions: spend.instructions, account: account, network: network,
                                          effect: .createCode(new, spend: spend), registers: false,
                                          authorities: [.account(account)])
    }

    /// Builds the deposit from the account's public balance that funds a new redeem code, with the reserve that pays
    /// for redeeming it, in one transaction that needs no proof and leaves the account's private balance as it is.
    ///
    /// - Parameters:
    ///   - amount: The amount that the code holds, in the asset's smallest unit.
    ///   - asset: The asset that the code holds.
    ///   - account: The account that creates the code, signs, and pays.
    ///   - network: The network of the code.
    ///   - client: The network's client.
    /// - Returns: The prepared deposit.
    /// - Throws: ``PrivateBalanceError/turnedOff`` without private-balance keys on this device,
    ///   ``PrivateBalanceError/unavailable`` without a tree for new notes, or a validation, storage, provider, or
    ///   cancellation error.
    func preparedDepositCode(holding amount: UInt64, of asset: PrivateAsset, from account: Account,
                             on network: Network, client: Client) async throws -> PreparedPrivateTransaction {
        guard amount > 0 else { throw Transactions.ValidationError.invalidAmount }
        let generation = generation
        let id = Self.noteID(of: account, on: network)
        async let rent = ShieldedPool.registryRecordRent(using: client)
        guard let keys = try await keyRecord(of: account, from: generation) else { throw PrivateBalanceError.turnedOff }
        let index = try await heldIndex(of: id, from: keys, generation: generation, client: client)
        let oneTime = try keys.oneTimeAccount(at: index)
        let codeAccount = try oneTime.shieldedAccount
        let codeState = try await NoteSyncState().synced(for: codeAccount, rpc: client, indexer: client)
        guard let treeID = codeState.outputTreeID else { throw PrivateBalanceError.unavailable }
        let new = try newCode(at: index, of: oneTime, holding: amount, of: asset, rent: try await rent,
                              treeFee: try await ShieldedPool.treeFee(of: [treeID], using: client), network: network)
        let instructions = [
            try ShieldedPool.deposit(new.amount, of: new.asset, from: account.address, to: try codeAccount.recipient,
                                     treeID: treeID),
            try SystemProgram.transfer(from: account.address, to: try keys.oneTimeAddress(at: index),
                                       lamports: new.reserve),
        ]
        return PreparedPrivateTransaction(instructions: instructions, account: account, network: network,
                                          effect: .depositCode(new), registers: false,
                                          authorities: [.account(account)])
    }

    /// Returns a new code at an index of the code root, with the reserve that pays for redeeming it into any account.
    ///
    /// - Parameters:
    ///   - index: The code's index.
    ///   - oneTime: The one-time account at the index.
    ///   - amount: The amount that the code holds, in the asset's smallest unit.
    ///   - asset: The asset that the code holds.
    ///   - rent: The rent of a registration record, in lamports.
    ///   - treeFee: The fee of the tree that receives the code's note, in lamports.
    ///   - network: The network of the code.
    /// - Returns: The new code.
    /// - Throws: ``Transactions/ValidationError/invalidAmount`` if the reserve overflows.
    private func newCode(at index: UInt32, of oneTime: OneTimeAccount, holding amount: UInt64, of asset: PrivateAsset,
                         rent: UInt64, treeFee: UInt64, network: Network) throws -> NewRedeemCode {
        NewRedeemCode(index: index, code: try RedeemCode(secret: oneTime.secret, network: network), asset: asset,
                      amount: amount, reserve: try Redemption.reserve(rent: rent, treeFee: treeFee))
    }

    /// Builds the redeem of a code into an account's private balance.
    ///
    /// - Parameters:
    ///   - code: The code to redeem.
    ///   - account: The account that receives the code's amount.
    ///   - network: The network of the account's private balance.
    ///   - client: The network's client.
    /// - Returns: The prepared sweep.
    /// - Throws: A ``PrivateBalanceError``, or a derivation, storage, provider, proof, or cancellation error.
    func preparedRedeem(of code: RedeemCode, into account: Account, on network: Network,
                        client: Client) async throws -> PreparedPrivateTransaction {
        async let savedKeys = keyRecord(of: account, from: generation)
        let oneTime = try OneTimeAccount(secret: code.secret)
        guard let keys = try await savedKeys else { throw PrivateBalanceError.turnedOff }
        return try await preparedRedemption(of: oneTime, into: account, keys: keys, on: network, takingBack: nil,
                                            client: client)
    }

    /// Builds the take-back of one of the account's own codes into its private balance.
    ///
    /// - Parameters:
    ///   - index: The code's index under the account's code root.
    ///   - account: The account that created the code.
    ///   - network: The network of the account's private balance.
    ///   - client: The network's client.
    /// - Returns: The prepared sweep.
    /// - Throws: A ``PrivateBalanceError``, or a derivation, storage, provider, proof, or cancellation error.
    func preparedTakeBack(at index: UInt32, into account: Account, on network: Network,
                          client: Client) async throws -> PreparedPrivateTransaction {
        guard let keys = try await keyRecord(of: account, from: generation) else { throw PrivateBalanceError.turnedOff }
        return try await preparedRedemption(of: keys.oneTimeAccount(at: index), into: account, keys: keys, on: network,
                                            takingBack: index, client: client)
    }

    /// Builds the sweep of a code's one-time account into an account's private balance.
    ///
    /// - Parameters:
    ///   - oneTime: The code's one-time account.
    ///   - account: The account that receives the code's amount.
    ///   - keys: The receiving account's keys.
    ///   - network: The network of the account's private balance.
    ///   - index: The index of the account's own code that this takes back, or `nil` for a redeem.
    ///   - client: The network's client.
    /// - Returns: The prepared sweep.
    /// - Throws: A ``PrivateBalanceError`` for a code or account that can't be swept, or a derivation, provider,
    ///   proof, or cancellation error.
    func preparedRedemption(of oneTime: OneTimeAccount, into account: Account, keys: PrivateBalanceKeyRecord,
                            on network: Network, takingBack index: UInt32?,
                            client: Client) async throws -> PreparedPrivateTransaction {
        let shielded = try keys.shieldedAccount(for: account.address)
        let code = try oneTime.shieldedAccount
        async let codeNotes = NoteSyncState().syncedToEnd(for: code, rpc: client, indexer: client)
        async let synced = sharedSync(of: account, on: network)
        async let balances = Self.lamports(of: [code.signingAddress], using: client)
        async let cost = shielded.registrationCost(using: client)
        let (state, outcome, lamports, registrationCost) = try await (codeNotes, synced, balances, cost)
        guard !state.hasUnconfirmedNotes else { throw PrivateBalanceError.codeNotReady }
        guard let balance = lamports.first, balance > 0 else { throw PrivateBalanceError.codeRedeemed }
        guard let asset = PrivateAsset.spendable(in: state) else { throw PrivateBalanceError.codeNotReady }
        guard let outputTree = state.outputTreeID else { throw PrivateBalanceError.unavailable }
        let registers = switch outcome {
        case .off: throw PrivateBalanceError.turnedOff
        case .unavailable: throw PrivateBalanceError.unavailable
        case .unregistered: true
        case .synced: false
        }
        let recipient = try shielded.recipient
        let spend = try await state.spend(state.spendableAmount(of: asset), of: asset, to: .transfer(recipient),
                                          from: code, rpc: client, prover: client)
        let treeFee = try await ShieldedPool.treeFee(of: spend.treeIDs, using: client)
        let available = try Redemption.availableLamports(of: balance, registrationCost: registers ? registrationCost : 0,
                                                         treeFee: treeFee)
        let registration = registers ? [try shielded.register(paidBy: code.signingAddress)] : []
        let redemption = try Redemption(instructions: registration + spend.instructions, asset: asset,
                                        noteAmount: spend.amount, availableLamports: available,
                                        source: code.signingAddress, recipient: recipient, treeID: outputTree,
                                        takenBackIndex: index)
        return PreparedPrivateTransaction(instructions: try redemption.transactionInstructions, account: account,
                                          network: network, effect: .redeem(redemption), registers: registers,
                                          authorities: [.oneTime(oneTime)] + (registers ? [.account(account)] : []))
    }

    /// Records a settled transaction's change to the account's codes entry.
    ///
    /// - Parameters:
    ///   - effect: The transaction's effect.
    ///   - outcome: Whether it succeeded, failed, or was dropped.
    ///   - signature: The transaction's signature.
    ///   - id: The account's codes entry on the network.
    ///   - generation: The ``generation`` when the completion started.
    /// - Throws: `CancellationError` if ``removeAll()`` ran after `generation`, or a storage error.
    func recordCode(of effect: PreparedPrivateTransaction.Effect, outcome: TransactionOutcome.Status, signature: String,
                    id: String, from generation: Int) async throws {
        switch (effect, outcome) {
        case (.createCode(let new, _), .succeeded), (.depositCode(let new), .succeeded):
            let record = RedeemCodeRecord(new, created: .now, fundingSignature: signature)
            try await update(\.codes, from: generation) {
                $0[id, default: RedeemCodeLedger(isDiscovered: false)].add(record)
            }
        case (.createCode(let new, _), _), (.depositCode(let new), _):
            try await update(\.codes, from: generation) { $0[id]?.release(new.index) }
        case (.redeem(let redemption), .succeeded):
            guard let index = redemption.takenBackIndex else { return }
            try await update(\.codes, from: generation) { $0[id]?.remove([index]) }
        case (.redeem, _), (.deposit, _), (.mergedDeposit, _), (.spend, _), (.merge, _):
            return
        }
    }

    /// Chooses the index of a new code after the entry's earlier choices, and keeps it pending in the codes entry.
    ///
    /// - Parameters:
    ///   - id: The account's codes entry on the network.
    ///   - keys: The account's keys.
    ///   - generation: The ``generation`` when the preparation started.
    ///   - client: The network's client.
    /// - Returns: The pending index.
    /// - Throws: `CancellationError` if ``removeAll()`` ran after `generation`,
    ///   ``Wallet/OneTimeAccountError/invalidIndex`` once every index is used, or a storage, derivation, or provider
    ///   error.
    private func heldIndex(of id: String, from keys: PrivateBalanceKeyRecord, generation: Int,
                           client: Client) async throws -> UInt32 {
        let previous = choices[id]
        let choice = Task {
            _ = await previous?.result
            return try await chosenIndex(of: id, from: keys, generation: generation, client: client)
        }
        choices[id] = choice
        let result = await choice.result
        if choices[id] == choice { choices[id] = nil }
        return try result.get()
    }

    /// Chooses the index of a new code and keeps it pending.
    ///
    /// - Parameters:
    ///   - id: The account's codes entry on the network.
    ///   - keys: The account's keys.
    ///   - generation: The ``generation`` when the preparation started.
    ///   - client: The network's client.
    /// - Returns: The pending index.
    /// - Throws: `CancellationError` if ``removeAll()`` ran after `generation`,
    ///   ``Wallet/OneTimeAccountError/invalidIndex`` once every index is used, or a storage, derivation, or provider
    ///   error.
    private func chosenIndex(of id: String, from keys: PrivateBalanceKeyRecord, generation: Int,
                             client: Client) async throws -> UInt32 {
        let start = try await rebuilding(\.codes, from: generation) { try await $0.load() }?[id]?.nextIndex ?? 0
        var candidates = RedeemCodeScan.candidates(from: start, count: RedeemCodeScan.choiceBatchSize)
        while let last = candidates.last {
            let used = try await RedeemCodeScan.fundings(of: candidates, from: keys, using: client).map(\.index)
            if let index = RedeemCodeScan.choice(in: candidates, used: Set(used)) {
                let code = PendingRedeemCode(index: index, created: .now)
                try await update(\.codes, from: generation) {
                    $0[id, default: RedeemCodeLedger(isDiscovered: false)].hold(code)
                }
                return index
            }
            candidates = RedeemCodeScan.candidates(from: last + 1, count: RedeemCodeScan.choiceBatchSize)
        }
        throw OneTimeAccountError.invalidIndex
    }

    /// Scans the account's one-time accounts from index 0 for codes with unspent notes.
    ///
    /// - Parameters:
    ///   - keys: The account's keys.
    ///   - client: The network's client.
    /// - Returns: A ledger with the codes that hold unspent notes and the index above the highest used one, which is
    ///   discovered unless a code's notes aren't confirmed yet, so that a later scan runs again; the status of each
    ///   checked index; and the lamports of each paid one-time account, by index.
    /// - Throws: A derivation, sync, or provider error.
    private func discovered(from keys: PrivateBalanceKeyRecord, client: Client) async throws
        -> (ledger: RedeemCodeLedger, statuses: [UInt32: RedeemCodeScan.Status], lamports: [UInt32: UInt64]) {
        var fundings: [RedeemCodeScan.Funding] = []
        var checked: [UInt32] = []
        var candidates = RedeemCodeScan.candidates(from: 0, count: RedeemCodeScan.discoveryBatchSize)
        while let last = candidates.last {
            let found = try await RedeemCodeScan.fundings(of: candidates, from: keys, using: client)
            checked += candidates
            guard !found.isEmpty else { break }
            fundings += found
            candidates = RedeemCodeScan.candidates(from: last + 1, count: RedeemCodeScan.discoveryBatchSize)
        }
        async let found = RedeemCodeScan.statuses(of: checked, funded: fundings, from: keys, rpc: client,
                                                  indexer: client)
        async let balances = Self.lamports(of: fundings.map(\.address), using: client)
        let (statuses, reserves) = try await (found, balances)
        let records = zip(fundings, reserves).compactMap { funding, reserve -> RedeemCodeRecord? in
            guard case .unspent(let asset, let amount, _)? = statuses[funding.index] else { return nil }
            return RedeemCodeRecord(index: funding.index, asset: asset, amount: amount, reserve: reserve,
                                    created: .now, fundingSignature: funding.signature)
        }
        let ledger = RedeemCodeLedger(records: records, nextIndex: fundings.last.map { $0.index + 1 } ?? 0,
                                      isDiscovered: !statuses.values.contains(.unconfirmed))
        return (ledger, statuses, Dictionary(uniqueKeysWithValues: zip(fundings.map(\.index), reserves)))
    }

    /// Reads accounts' finalized lamports.
    ///
    /// - Parameters:
    ///   - addresses: The accounts' addresses.
    ///   - client: The network's client.
    /// - Returns: Each account's lamports, zero for a missing account, in the addresses' order.
    /// - Throws: An error from ``RPC/RPC/accounts(at:minContextSlot:)``.
    @concurrent
    private static func lamports(of addresses: [Address], using client: Client) async throws -> [UInt64] {
        try await addresses.chunks(ofCount: 100).concurrentMap { batch in
            try await client.accounts(at: batch.map(\.value)).value.map { $0?.lamports ?? 0 }
        }.flatMap(\.self)
    }
}
