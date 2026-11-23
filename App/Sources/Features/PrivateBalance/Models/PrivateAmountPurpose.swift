import Foundation
import Privacy
import Transactions

/// What an amount of a private-balance asset is for, such as a move between balances or a new Cash Code.
@MainActor
protocol PrivateAmountPurpose {
    /// The kind of transaction that the amount opens.
    associatedtype Proposal: TransactionProposal

    /// The balance that the amount leaves.
    var source: PaymentModel.Balance { get }

    /// Returns the keypad's title for a token.
    ///
    /// - Parameter symbol: The token's symbol, such as SOL.
    /// - Returns: The title, such as Make SOL Private.
    func title(of symbol: String) -> LocalizedStringResource

    /// Returns the proposal of a typed amount.
    ///
    /// - Parameters:
    ///   - sent: The typed amount.
    ///   - asset: The asset of the amount.
    ///   - privateAsset: The pool's asset of `asset`.
    ///   - balances: The private balances of every account.
    /// - Returns: The proposal.
    func proposal(sending sent: TokenAmount, of asset: Asset, as privateAsset: PrivateAsset,
                  balances: any PrivateBalancing) -> Proposal
}
