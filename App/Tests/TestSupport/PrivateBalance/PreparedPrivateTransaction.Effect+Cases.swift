import Privacy
@testable import widgets

extension PreparedPrivateTransaction.Effect {
    var spend: PrivateSpend? {
        if case .spend(let spend) = self { spend } else { nil }
    }

    var merge: (spend: PrivateSpend, following: Int)? {
        if case .merge(let spend, let following) = self { (spend, following) } else { nil }
    }

    var codeCreation: (new: NewRedeemCode, spend: PrivateSpend)? {
        if case .createCode(let new, let spend) = self { (new, spend) } else { nil }
    }

    var codeDeposit: NewRedeemCode? {
        if case .depositCode(let new) = self { new } else { nil }
    }

    var redemption: Redemption? {
        if case .redeem(let redemption) = self { redemption } else { nil }
    }
}
