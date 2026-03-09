import XCTest
@testable import Kanverta

// MARK: - TipCalculatorService Tests

final class TipCalculatorServiceTests: XCTestCase {

    func testCalculateTipBasic() {
        let result = TipCalculatorService.calculateTip(billAmount: 100, tipPercentage: 15, splitCount: 1)
        XCTAssertEqual(result.tipAmount, 15.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 115.0, accuracy: 0.01)
        XCTAssertEqual(result.perPersonAmount, 115.0, accuracy: 0.01)
        XCTAssertEqual(result.perPersonTip, 15.0, accuracy: 0.01)
    }

    func testCalculateTipWithSplit() {
        let result = TipCalculatorService.calculateTip(billAmount: 100, tipPercentage: 20, splitCount: 4)
        XCTAssertEqual(result.tipAmount, 20.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 120.0, accuracy: 0.01)
        XCTAssertEqual(result.perPersonAmount, 30.0, accuracy: 0.01)
        XCTAssertEqual(result.perPersonTip, 5.0, accuracy: 0.01)
    }

    func testCalculateTipZeroPercent() {
        let result = TipCalculatorService.calculateTip(billAmount: 50, tipPercentage: 0, splitCount: 1)
        XCTAssertEqual(result.tipAmount, 0.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 50.0, accuracy: 0.01)
    }

    func testCalculateTipZeroBill() {
        let result = TipCalculatorService.calculateTip(billAmount: 0, tipPercentage: 20, splitCount: 1)
        XCTAssertEqual(result.tipAmount, 0.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 0.0, accuracy: 0.01)
    }

    func testCalculateTipSplitCountClampedToOne() {
        // splitCount of 0 or negative should be treated as 1
        let result = TipCalculatorService.calculateTip(billAmount: 100, tipPercentage: 10, splitCount: 0)
        XCTAssertEqual(result.perPersonAmount, 110.0, accuracy: 0.01)
    }

    func testCalculateTipSplitCountNegative() {
        let result = TipCalculatorService.calculateTip(billAmount: 100, tipPercentage: 10, splitCount: -5)
        XCTAssertEqual(result.perPersonAmount, 110.0, accuracy: 0.01)
    }

    func testCalculateTipHighPercentage() {
        let result = TipCalculatorService.calculateTip(billAmount: 100, tipPercentage: 100, splitCount: 2)
        XCTAssertEqual(result.tipAmount, 100.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 200.0, accuracy: 0.01)
        XCTAssertEqual(result.perPersonAmount, 100.0, accuracy: 0.01)
    }

    func testCalculateTipLargeBill() {
        let result = TipCalculatorService.calculateTip(billAmount: 10000, tipPercentage: 18, splitCount: 10)
        XCTAssertEqual(result.tipAmount, 1800.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 11800.0, accuracy: 0.01)
        XCTAssertEqual(result.perPersonAmount, 1180.0, accuracy: 0.01)
        XCTAssertEqual(result.perPersonTip, 180.0, accuracy: 0.01)
    }
}

// MARK: - TaxCalculatorService Tests

final class TaxCalculatorServiceTests: XCTestCase {

    // MARK: - addTax

    func testAddTaxBasic() {
        let result = TaxCalculatorService.addTax(amount: 100, rate: 10)
        XCTAssertEqual(result.originalAmount, 100.0, accuracy: 0.01)
        XCTAssertEqual(result.taxAmount, 10.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 110.0, accuracy: 0.01)
        XCTAssertEqual(result.taxRate, 10.0, accuracy: 0.01)
    }

    func testAddTaxZeroRate() {
        let result = TaxCalculatorService.addTax(amount: 100, rate: 0)
        XCTAssertEqual(result.taxAmount, 0.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 100.0, accuracy: 0.01)
    }

    func testAddTaxZeroAmount() {
        let result = TaxCalculatorService.addTax(amount: 0, rate: 10)
        XCTAssertEqual(result.taxAmount, 0.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 0.0, accuracy: 0.01)
    }

    func testAddTaxJapanRate() {
        // Japan consumption tax: 10%
        let result = TaxCalculatorService.addTax(amount: 1000, rate: 10)
        XCTAssertEqual(result.taxAmount, 100.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 1100.0, accuracy: 0.01)
    }

    func testAddTaxHighRate() {
        // Hungary VAT: 27%
        let result = TaxCalculatorService.addTax(amount: 100, rate: 27)
        XCTAssertEqual(result.taxAmount, 27.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 127.0, accuracy: 0.01)
    }

    // MARK: - removeTax

    func testRemoveTaxBasic() {
        let result = TaxCalculatorService.removeTax(amountWithTax: 110, rate: 10)
        XCTAssertEqual(result.originalAmount, 100.0, accuracy: 0.01)
        XCTAssertEqual(result.taxAmount, 10.0, accuracy: 0.01)
        XCTAssertEqual(result.totalAmount, 110.0, accuracy: 0.01)
    }

    func testRemoveTaxZeroRate() {
        let result = TaxCalculatorService.removeTax(amountWithTax: 100, rate: 0)
        XCTAssertEqual(result.originalAmount, 100.0, accuracy: 0.01)
        XCTAssertEqual(result.taxAmount, 0.0, accuracy: 0.01)
    }

    func testRemoveTaxRoundTrip() {
        // addTax then removeTax should give back original
        let added = TaxCalculatorService.addTax(amount: 85.50, rate: 8.875)
        let removed = TaxCalculatorService.removeTax(amountWithTax: added.totalAmount, rate: 8.875)
        XCTAssertEqual(removed.originalAmount, 85.50, accuracy: 0.01)
    }

    func testRemoveTaxLargeAmount() {
        let result = TaxCalculatorService.removeTax(amountWithTax: 12700, rate: 27)
        XCTAssertEqual(result.originalAmount, 10000.0, accuracy: 0.01)
        XCTAssertEqual(result.taxAmount, 2700.0, accuracy: 0.01)
    }
}

// MARK: - BillSplitService Tests

final class BillSplitServiceTests: XCTestCase {

    func testSplitBillBasic() {
        let result = BillSplitService.splitBill(totalAmount: 100, people: 4, tipPercent: 20)
        XCTAssertEqual(result.tipTotal, 20.0, accuracy: 0.01)
        XCTAssertEqual(result.totalWithTip, 120.0, accuracy: 0.01)
        XCTAssertEqual(result.perPerson, 30.0, accuracy: 0.01)
        XCTAssertEqual(result.tipPerPerson, 5.0, accuracy: 0.01)
    }

    func testSplitBillOnePerson() {
        let result = BillSplitService.splitBill(totalAmount: 50, people: 1, tipPercent: 15)
        XCTAssertEqual(result.tipTotal, 7.50, accuracy: 0.01)
        XCTAssertEqual(result.totalWithTip, 57.50, accuracy: 0.01)
        XCTAssertEqual(result.perPerson, 57.50, accuracy: 0.01)
    }

    func testSplitBillZeroTip() {
        let result = BillSplitService.splitBill(totalAmount: 100, people: 5, tipPercent: 0)
        XCTAssertEqual(result.tipTotal, 0.0, accuracy: 0.01)
        XCTAssertEqual(result.totalWithTip, 100.0, accuracy: 0.01)
        XCTAssertEqual(result.perPerson, 20.0, accuracy: 0.01)
        XCTAssertEqual(result.tipPerPerson, 0.0, accuracy: 0.01)
    }

    func testSplitBillZeroPeople() {
        // 0 people should be clamped to 1
        let result = BillSplitService.splitBill(totalAmount: 100, people: 0, tipPercent: 10)
        XCTAssertEqual(result.perPerson, 110.0, accuracy: 0.01)
    }

    func testSplitBillNegativePeople() {
        let result = BillSplitService.splitBill(totalAmount: 100, people: -3, tipPercent: 10)
        XCTAssertEqual(result.perPerson, 110.0, accuracy: 0.01)
    }

    func testSplitBillZeroAmount() {
        let result = BillSplitService.splitBill(totalAmount: 0, people: 4, tipPercent: 20)
        XCTAssertEqual(result.tipTotal, 0.0, accuracy: 0.01)
        XCTAssertEqual(result.totalWithTip, 0.0, accuracy: 0.01)
        XCTAssertEqual(result.perPerson, 0.0, accuracy: 0.01)
    }

    func testSplitBillLargeGroup() {
        let result = BillSplitService.splitBill(totalAmount: 500, people: 10, tipPercent: 18)
        XCTAssertEqual(result.tipTotal, 90.0, accuracy: 0.01)
        XCTAssertEqual(result.totalWithTip, 590.0, accuracy: 0.01)
        XCTAssertEqual(result.perPerson, 59.0, accuracy: 0.01)
        XCTAssertEqual(result.tipPerPerson, 9.0, accuracy: 0.01)
    }
}
