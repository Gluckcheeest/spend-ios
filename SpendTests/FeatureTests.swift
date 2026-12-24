import XCTest
@testable import Spend

/// Логика новых разделов: деление в семье, плавающие платежи, питомцы, вопросы к Spend, бюджет.
final class FamilyTests: XCTestCase {
    func testFairShareSettle() {
        let moves = FairShare.settle([("Алекс", 60), ("Мария", -40), ("Кеша", -20)])
        XCTAssertEqual(moves.count, 2)
        XCTAssertEqual(moves.reduce(0) { $0 + $1.amount }, 60, accuracy: 0.001)
        XCTAssertTrue(moves.allSatisfy { $0.to == "Алекс" })
        XCTAssertEqual(moves.first { $0.from == "Мария" }?.amount ?? 0, 40, accuracy: 0.001)
    }

    func testFairShareIgnoresCents() {
        XCTAssertTrue(FairShare.settle([("A", 0.3), ("B", -0.3)]).isEmpty)
        XCTAssertTrue(FairShare.settle([]).isEmpty)
    }

    func testWeightsEqualByDefault() {
        let d = AppData()
        let w = FamilyMath.weights(d, members: ["A", "B"])
        XCTAssertEqual(w.weights["A"] ?? 0, 0.5, accuracy: 0.001)
        XCTAssertFalse(w.fallback)
    }

    func testWeightsByIncome() {
        var d = AppData()
        d.family.shareMode = 1
        d.family.incomes = ["A": 3000, "B": 1000]
        let w = FamilyMath.weights(d, members: ["A", "B"])
        XCTAssertEqual(w.weights["A"] ?? 0, 0.75, accuracy: 0.001)
        XCTAssertEqual(w.weights["B"] ?? 0, 0.25, accuracy: 0.001)
        XCTAssertFalse(w.fallback)
    }

    func testWeightsByIncomeFallsBackWhenMissing() {
        var d = AppData()
        d.family.shareMode = 1
        d.family.incomes = ["A": 3000]
        let w = FamilyMath.weights(d, members: ["A", "B"])
        XCTAssertTrue(w.fallback)
        XCTAssertEqual(w.weights["B"] ?? 0, 0.5, accuracy: 0.001)
    }

    func testWeightsByPercents() {
        var d = AppData()
        d.family.shareMode = 2
        d.family.percents = ["A": 70, "B": 30]
        let w = FamilyMath.weights(d, members: ["A", "B"])
        XCTAssertEqual(w.weights["A"] ?? 0, 0.7, accuracy: 0.001)
    }
}

final class VariablePaymentTests: XCTestCase {
    func testEstimateUsesLastThree() {
        var r = RecurringPayment(name: "Электричество", amount: 40, currency: "EUR", nextDate: Date())
        r.variable = true
        XCTAssertTrue(r.isVariable)
        XCTAssertEqual(r.estimate, 40, accuracy: 0.001)
        let day: TimeInterval = 86_400
        r.recordPaid(30, on: Date().addingTimeInterval(-90 * day))
        r.recordPaid(50, on: Date().addingTimeInterval(-60 * day))
        r.recordPaid(45, on: Date().addingTimeInterval(-30 * day))
        r.recordPaid(55, on: Date())
        XCTAssertEqual(r.estimate, 50, accuracy: 0.001)
        XCTAssertEqual(r.lastPaid?.amount, 55)
    }

    func testPaidHistoryKeepsTwelve() {
        var r = RecurringPayment(name: "Газ", amount: 20, currency: "EUR", nextDate: Date())
        for i in 0..<15 { r.recordPaid(Double(i), on: Date().addingTimeInterval(Double(i) * 86_400)) }
        XCTAssertEqual(r.paidAmounts?.count, 12)
        XCTAssertEqual(r.lastPaid?.amount, 14)
    }

    func testFixedPaymentIsNotVariable() {
        let r = RecurringPayment(name: "Netflix", amount: 12.99, currency: "EUR", nextDate: Date())
        XCTAssertFalse(r.isVariable)
        XCTAssertEqual(r.estimate, 12.99, accuracy: 0.001)
    }
}

final class PetTests: XCTestCase {
    private func data() -> (AppData, Pet, Pet) {
        var d = AppData()
        let a = Pet(name: "Бублик"), b = Pet(name: "Мира", species: .cat)
        d.pets = [a, b]
        return (d, a, b)
    }

    func testPetCategory() {
        let (d, _, _) = data()
        XCTAssertTrue(d.isPetCategory("pets"))
        XCTAssertFalse(d.isPetCategory("cafe.coffee"))
        XCTAssertFalse(d.isPetCategory(nil))
    }

    func testShareSplitsBetweenPets() {
        let (d, a, b) = data()
        var t = Txn(kind: .expense, amount: 30, currency: d.base, accountID: nil, categoryID: "pets")
        t.petIDs = [a.id, b.id]
        XCTAssertEqual(d.petShare(t, a.id), 15, accuracy: 0.001)
        XCTAssertEqual(d.petShare(t, b.id), 15, accuracy: 0.001)
        XCTAssertEqual(d.petShare(t, nil), 0, accuracy: 0.001)
    }

    func testCommonSpend() {
        let (d, a, _) = data()
        let t = Txn(kind: .expense, amount: 12, currency: d.base, accountID: nil, categoryID: "pets")
        XCTAssertEqual(d.petShare(t, nil), 12, accuracy: 0.001)
        XCTAssertEqual(d.petShare(t, a.id), 0, accuracy: 0.001)
    }

    func testPetSpendInRange() {
        var (d, a, _) = data()
        var t = Txn(kind: .expense, amount: 20, currency: d.base, accountID: nil, categoryID: "pets")
        t.petIDs = [a.id]
        d.txns = [t, Txn(kind: .expense, amount: 99, currency: d.base, accountID: nil, categoryID: "cafe.coffee")]
        let iv = DateInterval(start: Date().addingTimeInterval(-3600), end: Date().addingTimeInterval(3600))
        XCTAssertEqual(d.petSpend(a.id, in: iv), 20, accuracy: 0.001)
    }
}

final class AskTests: XCTestCase {
    func testUnderstandsRange() {
        let d = AppData()
        XCTAssertEqual(AskEngine.parseRules("сколько я потратил в прошлом месяце", data: d).range, .lastMonth)
        XCTAssertEqual(AskEngine.parseRules("траты за год", data: d).range, .thisYear)
    }

    func testUnderstandsIncome() {
        let q = AskEngine.parseRules("сколько я заработал в этом году", data: AppData())
        XCTAssertEqual(q.scope, .income)
        XCTAssertEqual(q.range, .thisYear)
    }

    func testEnglish() {
        let q = AskEngine.parseRules("how much did I spend last month", data: AppData())
        XCTAssertEqual(q.range, .lastMonth)
        XCTAssertEqual(q.scope, .expense)
    }

    func testNormalize() {
        XCTAssertEqual(AskEngine.normalize("Ёлка Café"), "елка cafe")
    }
}

final class BudgetTests: XCTestCase {
    func testSpanCoversToday() {
        var d = AppData()
        d.settings.monthlyBudget = 1000
        XCTAssertTrue(d.budgetSpan.contains(Date()))
    }
}
