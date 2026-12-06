import XCTest
@testable import MoneyFlo

final class MoneyTests: XCTestCase {
    func testMinorUnitConversion() {
        XCTAssertEqual(Money.minorUnits(Decimal(string: "50.25")!), 5_025)
        XCTAssertEqual(Money.minorUnits(Decimal(string: "0.005")!), 1)
        XCTAssertEqual(Money.decimal(minor: 5_025), Decimal(string: "50.25"))
    }

    func testConversionRoundsHalfUpToCents() {
        let rate = Decimal(string: "0.01535")!
        XCTAssertEqual(Money.convertedMinorUnits(amountMinor: 100, rate: rate), 2)
    }

    func testRateParsing() {
        XCTAssertEqual(Money.decimalRate("65.164"), Decimal(string: "65.164"))
        XCTAssertNil(Money.decimalRate(""))
        XCTAssertEqual(Money.rateString(Decimal(string: "1.5")!), "1.5")
    }

    func testMonthKey() {
        var components = DateComponents()
        components.year = 2026
        components.month = 12
        components.day = 5
        let date = Calendar.current.date(from: components)!
        XCTAssertEqual(Money.monthKey(for: date), "2026-12")
    }

    func testCurrencyFormattingContainsCurrency() {
        let formatted = Money.formatted(minor: 12_345, currency: .CAD)
        XCTAssertFalse(formatted.isEmpty)
        XCTAssertTrue(formatted.contains("123") || formatted.contains("123.45"))
    }
}
