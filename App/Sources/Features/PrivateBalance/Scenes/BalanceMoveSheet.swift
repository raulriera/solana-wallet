import SwiftUI

/// Presents the keypad of a move of a token between the account's balances.
struct BalanceMoveSheet: View {
    let move: PrivateAmount<BalanceMoveProposal.Direction>

    var body: some View {
        NavigationStack {
            ReviewableAmountScreen<
                PrivateAmount<BalanceMoveProposal.Direction>, BalanceMoveReviewScreen, BalanceMoveResultScreen
            >(amount: move)
                .cancellationAction()
        }
        .limitedTextSize()
        .dismissParentContainer()
    }
}
