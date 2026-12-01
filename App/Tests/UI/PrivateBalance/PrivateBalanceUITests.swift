import XCTest

@MainActor
final class PrivateBalanceUITests: XCTestCase {
    @objc(testMakingSOLPrivateShowsItPendingAndReturnError:)
    func `test Making SOL private shows it pending`() throws {
        let (app, privateBalance) = try openPrivateBalance()
        defer { app.terminate() }

        try privateBalance.startMove("Make SOL Private")
        try PaymentsPage(driver: app).enterAmount("0.001")
        try privateBalance.review()
        try privateBalance.approve("Make SOL Private")

        try privateBalance.expectResult("0.001 SOL is pending.")
    }

    @objc(testMakingSOLPublicMovesItToThePublicBalanceAndReturnError:)
    func `test Making SOL public moves it to the public balance`() throws {
        let (app, privateBalance) = try openPrivateBalance()
        defer { app.terminate() }

        try privateBalance.startMove("Make SOL Public")
        try PaymentsPage(driver: app).enterAmount("0.001")
        try privateBalance.review()
        try privateBalance.approve("Make SOL Public")

        try privateBalance.expectResult("0.001 SOL is in your public balance.")
    }

    @objc(testSendingSOLPrivatelyPutsItInTheRecipientsPrivateBalanceAndReturnError:)
    func `test Sending SOL privately puts it in the recipient's private balance`() throws {
        let (app, privateBalance) = try openPrivateBalance()
        defer { app.terminate() }

        try privateBalance.startMove("Send Privately")
        try app.tap(ContactsPage(driver: app).contact("Account 2"))
        try PaymentsPage(driver: app).enterAmount("0.001")
        try privateBalance.review()
        try privateBalance.approve("Send SOL Privately")

        try privateBalance.expectResult("0.001 SOL is in Account 2's private balance.")
    }

    @objc(testCreatingACashCodeAndRedeemingItIntoAnotherAccountMovesTheSOLAndReturnError:)
    func `test Creating a Cash Code and redeeming it into another account moves the SOL`() throws {
        let (app, privateBalance) = try openPrivateBalance()
        defer { app.terminate() }

        try createCode("0.001", in: app, privateBalance: privateBalance)
        try privateBalance.copyCode()
        try privateBalance.closeCode()
        try SettingsPage(driver: app).openAccounts().choose("Account 2")
        try PortfolioPage(driver: app).openReceive()
        try privateBalance.redeemCopiedCode()

        try privateBalance.expectResult("Code Redeemed")
    }

    @objc(testCreatingAndCancellingACashCodeReturnsItAndReturnError:)
    func `test Creating and cancelling a Cash Code returns it`() throws {
        let (app, privateBalance) = try openPrivateBalance()
        defer { app.terminate() }

        try createCode("0.001", in: app, privateBalance: privateBalance)
        try privateBalance.cancelCode()

        try privateBalance.expectResult("Code Cancelled")
    }

    private func createCode(_ amount: String, in app: UITestApp, privateBalance: PrivateBalancePage) throws {
        try privateBalance.startMove("Send Privately")
        try privateBalance.startCode()
        try PaymentsPage(driver: app).enterAmount(amount)
        try privateBalance.review()
        try privateBalance.approve("Create Cash Code")
    }

    private func openPrivateBalance() throws -> (UITestApp, PrivateBalancePage) {
        let app = UITestApp()
        app.launch(with: .devWallet)
        let settings = SettingsPage(driver: app)
        try settings.switchNetwork(to: "Devnet")
        try settings.openAccounts().chooseFirstAccount()
        try settings.useHelius(key: ProcessInfo.processInfo.environment["HELIUS_API_KEY"]!)
        let portfolio = PortfolioPage(driver: app)
        try portfolio.open()
        try app.tap(portfolio.holding("SOL"))
        try app.waitFor(portfolio.tokenDetails("Solana"))
        let privateBalance = PrivateBalancePage(driver: app)
        try privateBalance.turnOn()
        return (app, privateBalance)
    }
}
