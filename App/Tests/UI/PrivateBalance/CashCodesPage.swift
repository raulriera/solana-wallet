import XCTest

@MainActor
struct CashCodesPage {
    private static let errors = [
        "Can't Use Code", "Private Balance Unavailable", "Can't Complete Transaction", "Can't Prepare Transaction",
        "Couldn't Send Transaction", "Couldn't Turn On Private Balance", "Not Enough SOL",
    ]

    let driver: UITestApp

    func reviewButton(_ title: String) -> XCUIElement {
        driver.app.collectionViews.containing(NSPredicate(format: "label CONTAINS %@", "Paid by the code"))
            .buttons[title]
    }

    func startCode(file: StaticString = #filePath, line: UInt = #line) throws {
        try driver.tap(driver.app.buttons["Send with a Cash Code"], within: 60, file: file, line: line)
    }

    func copyCode(file: StaticString = #filePath, line: UInt = #line) throws {
        try tapRevealing(driver.app.buttons["Copy"], within: 120, file: file, line: line)
    }

    func close(file: StaticString = #filePath, line: UInt = #line) throws {
        try driver.tap(driver.app.buttons["Close"], file: file, line: line)
    }

    func cancelCode(file: StaticString = #filePath, line: UInt = #line) throws {
        try tapRevealing(driver.app.buttons["Cancel Code"], within: 120, file: file, line: line)
        try driver.tap(reviewButton("Cancel Code"), within: 120, unless: Self.errors, file: file, line: line)
    }

    func redeemCopiedCode(file: StaticString = #filePath, line: UInt = #line) throws {
        try tapRevealing(driver.app.buttons["Redeem Cash Code"], within: 60, file: file, line: line)
        try driver.tap(driver.pasteButton, file: file, line: line)
    }

    func expectResult(_ title: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let outcome = NSPredicate(format: "label CONTAINS %@", title)
        try driver.expectOutcome(driver.text(containing: title), matching: outcome, unless: Self.errors, within: 120,
                                 file: file, line: line)
    }

    private func tapRevealing(_ element: XCUIElement, within timeout: TimeInterval, file: StaticString,
                              line: UInt) throws {
        try driver.waitFor(element, within: timeout, file: file, line: line)
        driver.reveal(element, swiping: .up)
        try driver.tap(element, file: file, line: line)
    }
}
