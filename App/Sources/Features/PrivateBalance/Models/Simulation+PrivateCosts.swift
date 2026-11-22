import RPC
import Transactions

nonisolated extension Simulation {
    /// Returns the network fee of a simulated private-balance transaction that succeeded.
    ///
    /// - Parameter lackingFunds: The error when the transaction fails because its payer lacks SOL.
    /// - Returns: The network fee and the service tip, in lamports.
    /// - Throws: `lackingFunds` when the payer lacks SOL, or ``PrivateBalanceError/preparationFailed`` when the
    ///   transaction fails for another reason or its network fee is unknown.
    func checkedNetworkFee(lackingFunds: PrivateBalanceError) throws -> UInt64 {
        let execution = diagnostics.value
        guard execution.error == nil else {
            throw execution.lacksFunds ? lackingFunds : PrivateBalanceError.preparationFailed
        }
        guard let fee = networkFee else { throw PrivateBalanceError.preparationFailed }
        return fee
    }

    /// Returns the change that the simulation shows in an account's SOL.
    ///
    /// - Parameter address: The account.
    /// - Returns: The change, or `nil` when the simulation doesn't change or report it.
    func solChange(of address: Address) -> BalanceChange? {
        balanceChanges?.first { $0.owner == address && $0.asset == .nativeSOL }
    }

    /// Returns what an account's public SOL pays in the simulation beyond the SOL that it moves and the network fee.
    ///
    /// - Parameters:
    ///   - payer: The account whose public SOL pays.
    ///   - paid: The SOL that the public balance pays beyond the fees, such as into the private balance or a new token
    ///     account, in lamports.
    ///   - received: The SOL that the public balance receives from the private balance, in lamports.
    /// - Returns: The other fees, in lamports.
    /// - Throws: ``PrivateBalanceError/preparationFailed`` if the simulation doesn't report the network fee or the
    ///   account's SOL, or reports too little.
    func otherFee(of payer: Address, paying paid: UInt64, receiving received: UInt64) throws -> UInt64 {
        guard let networkFee, let change = solChange(of: payer) else { throw PrivateBalanceError.preparationFailed }
        let (incoming, incomingOverflow) = change.before.addingReportingOverflow(received)
        let (kept, keptOverflow) = change.after.addingReportingOverflow(paid)
        let (outgoing, outgoingOverflow) = kept.addingReportingOverflow(networkFee)
        guard !incomingOverflow, !keptOverflow, !outgoingOverflow, incoming >= outgoing else {
            throw PrivateBalanceError.preparationFailed
        }
        return incoming - outgoing
    }
}
