import Foundation

struct BillSplitResult {
    let totalWithTip: Double
    let perPerson: Double
    let tipTotal: Double
    let tipPerPerson: Double
}

enum BillSplitService {
    static func splitBill(totalAmount: Double, people: Int, tipPercent: Double) -> BillSplitResult {
        let count = max(people, 1)
        let tipTotal = totalAmount * (tipPercent / 100.0)
        let totalWithTip = totalAmount + tipTotal
        let perPerson = totalWithTip / Double(count)
        let tipPerPerson = tipTotal / Double(count)

        return BillSplitResult(
            totalWithTip: totalWithTip,
            perPerson: perPerson,
            tipTotal: tipTotal,
            tipPerPerson: tipPerPerson
        )
    }
}
