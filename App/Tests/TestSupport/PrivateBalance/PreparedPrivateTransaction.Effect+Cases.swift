import Privacy
@testable import widgets

extension PreparedPrivateTransaction.Effect {
    var spend: PrivateSpend? {
        if case .spend(let spend) = self { spend } else { nil }
    }

    var merge: (spend: PrivateSpend, following: Int)? {
        if case .merge(let spend, let following) = self { (spend, following) } else { nil }
    }

    var codeCreation: (spend: PrivateSpend, index: UInt32, code: RedeemCode, reserve: UInt64)? {
        guard case .createCode(let spend, let index, let code, let reserve) = self else { return nil }
        return (spend, index, code, reserve)
    }

    var redemption: Redemption? {
        if case .redeem(let redemption) = self { redemption } else { nil }
    }
}
