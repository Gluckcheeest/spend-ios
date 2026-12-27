import XCTest
@testable import Spend

final class ParserTests: XCTestCase {
    func testAmounts() {
        XCTAssertEqual(AmountParser.parse("12,50"), 12.5)
        XCTAssertEqual(AmountParser.parse("4.50 €"), 4.5)
        XCTAssertEqual(AmountParser.parse("1.234,56"), 1234.56)
        XCTAssertEqual(AmountParser.parse("1,234.56"), 1234.56)
        XCTAssertEqual(AmountParser.parse("-5,00"), 5)
        XCTAssertEqual(AmountParser.parse("1 200"), 1200)
        XCTAssertNil(AmountParser.parse("кофе"))
    }

    func testCurrency() {
        XCTAssertEqual(AmountParser.currency(in: "25 lei"), "RON")
        XCTAssertEqual(AmountParser.currency(in: "€4"), "EUR")
        XCTAssertEqual(AmountParser.currency(in: "10 USD"), "USD")
        XCTAssertNil(AmountParser.currency(in: "кофе 4"))
    }

    func testPhrase() {
        let items = PhraseParser.parse("кофе 4,50 и такси 12")
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items.first?.amount, 4.5)
        XCTAssertEqual(items.first?.text, "кофе")
        XCTAssertEqual(items.last?.amount, 12)
        let lei = PhraseParser.parse("такси 25 лей")
        XCTAssertEqual(lei.first?.currency, "RON")
        XCTAssertEqual(lei.first?.text, "такси")
        XCTAssertTrue(PhraseParser.parse("просто текст").isEmpty)
    }

    func testCategoryMatch() {
        let d = AppData()
        XCTAssertEqual(d.matchCategory("кофе")?.id, "cafe.coffee")
        XCTAssertEqual(d.matchCategory("такси")?.id, "transport.taxi")
        XCTAssertEqual(d.matchCategory("Starbucks")?.id, "cafe.coffee")
    }

    func testCalc() {
        XCTAssertEqual(Calc.evaluate("12+3.5"), 15.5)
        XCTAssertEqual(Calc.evaluate("20−4.25"), 15.75)
        XCTAssertEqual(Calc.evaluate("2+3×4"), 14)
        XCTAssertEqual(Calc.evaluate("100÷4−5"), 20)
        XCTAssertEqual(Calc.evaluate("12×3÷2"), 18)
        XCTAssertEqual(Calc.evaluate("5÷0"), 0)
        XCTAssertEqual(Calc.apply("±", to: "5+"), "5−")
        XCTAssertEqual(Calc.apply("±", to: "5÷"), "5+")
        XCTAssertEqual(Calc.apply("5", to: "0"), "5")
        XCTAssertEqual(Calc.apply(".", to: "1.5"), "1.5")
        XCTAssertEqual(Calc.apply("7", to: "1.25"), "1.25")
    }
}

final class ReceiptTests: XCTestCase {
    func testDiscountLines() {
        let r = ReceiptParser.parse(["S.C. LIDL ROMANIA S.R.L.", "Lapte 6,49", "Reducere Lidl Plus -1,20", "Paine 3,20", "Discount -0,50", "TOTAL 7,99", "CARD 7,99"])
        XCTAssertEqual(r.discount, 1.7)
        XCTAssertEqual(r.total, 7.99)
        XCTAssertFalse(r.items.contains { $0.amount == 1.2 })
    }

    func testDiscountSummary() {
        let r = ReceiptParser.parse(["KAUFLAND", "Cafea 24,99", "Reducere -2,00", "TOTAL 22,99", "Ai economisit: 4,30 lei"])
        XCTAssertEqual(r.discount, 4.3)
    }

    func testNoDiscount() {
        XCTAssertNil(ReceiptParser.parse(["Shop", "Milk 1,29", "TOTAL 1,29"]).discount)
    }

    func testLatinReceipt() {
        let r = ReceiptParser.parse(["S.C. LIDL ROMANIA S.R.L.", "Lapte 6,49", "Paine 3,20", "TOTAL 9,69", "CARD 9,69", "24.11.2026 21:48"])
        XCTAssertEqual(r.total, 9.69)
        XCTAssertEqual(r.merchant, "Lidl Romania")
        XCTAssertNotNil(r.date)
        XCTAssertFalse(r.candidates.contains(24.11))
    }

    func testReceiptItems() {
        let r = ReceiptParser.parse(["S.C. LIDL ROMANIA S.R.L.", "Lapte 6,49", "Paine 3,20", "TOTAL 9,69", "CARD 9,69"])
        XCTAssertEqual(r.items.map(\.name), ["Lapte", "Paine"])
        XCTAssertEqual(r.items.map(\.amount), [6.49, 3.20])
    }

    func testCrossCurrencyTransfer() {
        var d = AppData()
        let a = Account(name: "A", kind: .card, currency: "EUR", colorHex: 0), b = Account(name: "B", kind: .card, currency: "RON", colorHex: 0)
        d.accounts = [a, b]
        var t = Txn(kind: .transfer, amount: 100, currency: "EUR", accountID: a.id)
        t.toAccountID = b.id
        t.toAmount = 495
        d.txns = [t]
        XCTAssertEqual(d.balance(of: d.accounts[1]), 495, accuracy: 0.001)
        XCTAssertEqual(d.balance(of: d.accounts[0]), -100, accuracy: 0.001)
    }

    func testRussianReceipt() {
        let r = ReceiptParser.parse(["ООО Ромашка", "Кофе 150,00", "ИТОГО", "150,00", "Наличными 200,00", "Сдача 50,00"])
        XCTAssertEqual(r.total, 150)
        XCTAssertEqual(r.merchant, "Ромашка")
    }

    func testFallbackToMax() {
        let r = ReceiptParser.parse(["Cafe Nero", "Latte 4,20", "Croissant 2,90", "7,10"])
        XCTAssertEqual(r.total, 7.10)
    }
}

final class LogicTests: XCTestCase {
    private func sample() -> (AppData, UUID, UUID) {
        var d = AppData()
        let a = Account(name: "A", kind: .card, currency: "EUR", colorHex: 0, initialBalance: 100, isDefault: true)
        let b = Account(name: "B", kind: .savings, currency: "EUR", colorHex: 0)
        d.accounts = [a, b]
        return (d, a.id, b.id)
    }

    func testBalances() {
        var (d, a, b) = sample()
        d.add(Txn(kind: .expense, amount: 30, currency: "EUR", accountID: a))
        d.add(Txn(kind: .income, amount: 50, currency: "EUR", accountID: a))
        d.add(Txn(kind: .transfer, amount: 20, currency: "EUR", accountID: a, toAccountID: b))
        XCTAssertEqual(d.balance(of: d.accounts[0]), 100, accuracy: 0.001)
        XCTAssertEqual(d.balance(of: d.accounts[1]), 20, accuracy: 0.001)
        XCTAssertEqual(d.netWorth, 120, accuracy: 0.001)
        XCTAssertEqual(d.spentThisMonth, 30, accuracy: 0.001)
    }

    func testCurrencyConversion() {
        var (d, a, _) = sample()
        d.rates = FXRates(rates: ["EUR": 1, "RON": 5], updatedAt: Date())
        d.add(Txn(kind: .expense, amount: 50, currency: "RON", accountID: a))
        XCTAssertEqual(d.spentThisMonth, 10, accuracy: 0.001)
    }

    func testRecurringPostsMissed() {
        var (d, a, _) = sample()
        let past = Calendar.current.date(byAdding: .day, value: -40, to: Date())!
        d.recurring = [RecurringPayment(name: "Netflix", amount: 10, currency: "EUR", categoryID: "bills.subs", accountID: a, nextDate: past)]
        let n = d.postDueRecurring()
        XCTAssertEqual(n, 2)
        XCTAssertGreaterThan(d.recurring[0].nextDate, Date())
        XCTAssertEqual(d.postDueRecurring(), 0)
    }

    func testRulesLearnAndApply() {
        var (d, a, _) = sample()
        var t = Txn(kind: .expense, amount: 5, currency: "EUR", accountID: a, categoryID: "food", merchant: "Mega Image")
        d.add(t)
        t.categoryID = "food.super"
        d.update(t)
        let next = Txn(kind: .expense, amount: 7, currency: "EUR", accountID: a, merchant: "MEGA IMAGE 0123")
        d.add(next)
        XCTAssertEqual(d.txns.last?.categoryID, "food.super")
    }

    func testBudgetAllowance() {
        var (d, _, _) = sample()
        d.settings.monthlyBudget = 300
        XCTAssertEqual(d.perDayAllowance ?? 0, 300 / Double(d.daysLeftInMonth), accuracy: 0.001)
    }

    func testLimitWarning() {
        var (d, a, _) = sample()
        d.settings.categoryLimits = ["cafe": 100]
        d.add(Txn(kind: .expense, amount: 80, currency: "EUR", accountID: a, categoryID: "cafe.coffee"))
        let t = Txn(kind: .expense, amount: 10, currency: "EUR", accountID: a, categoryID: "cafe")
        d.add(t)
        XCTAssertNotNil(d.limitWarning(after: t))
        let t2 = Txn(kind: .expense, amount: 20, currency: "EUR", accountID: a, categoryID: "cafe")
        d.add(t2)
        XCTAssertNotNil(d.limitWarning(after: t2))
    }

    func testSettingsTolerantDecode() throws {
        let json = #"{"baseCurrency":"RON","monthlyBudget":900,"heroStyle":"unknown"}"#.data(using: .utf8)!
        let s = try JSONDecoder().decode(AppSettings.self, from: json)
        XCTAssertEqual(s.baseCurrency, "RON")
        XCTAssertEqual(s.monthlyBudget, 900)
        XCTAssertEqual(s.heroStyle, .number)
        XCTAssertTrue(s.paymentReminders)
    }

    func testTrackerMilestones() {
        var t = AbstainTracker(name: "x", dailyCost: 5, currency: "EUR")
        t.startDate = Calendar.current.date(byAdding: .day, value: -10, to: Date())!
        XCTAssertEqual(t.days(), 10)
        XCTAssertEqual(t.saved(), 50, accuracy: 0.001)
        XCTAssertEqual(t.nextMilestone(), 14)
    }
}

final class TransferTests: XCTestCase {
    func testCSVRoundTrip() {
        var d = AppData()
        let acc = Account(name: "Карта", kind: .card, currency: "EUR", colorHex: 0, isDefault: true)
        d.accounts = [acc]
        d.add(Txn(kind: .expense, amount: 4.5, currency: "EUR", accountID: acc.id, categoryID: "cafe.coffee", note: "латте, большой", merchant: "Starbucks"))
        d.add(Txn(kind: .income, amount: 1000, currency: "EUR", accountID: acc.id, categoryID: "in.salary"))
        let csv = DataTransfer.csv(d)
        var empty = AppData()
        empty.accounts = [acc]
        let parsed = DataTransfer.parse(csv, into: empty)
        XCTAssertEqual(parsed.txns.count, 2)
        XCTAssertEqual(parsed.skipped, 0)
        let coffee = parsed.txns.first { $0.kind == .expense }
        XCTAssertEqual(coffee?.amount, 4.5)
        XCTAssertEqual(coffee?.categoryID, "cafe.coffee")
        XCTAssertEqual(coffee?.note, "латте, большой")
        XCTAssertTrue(DataTransfer.dedupe(parsed.txns, against: d.txns).isEmpty)
    }

    func testBankCSV() {
        let csv = "Дата;Описание;Сумма\n24.11.2026;Uber trip;-15,90\n25.11.2026;Salary;2500,00\n"
        let r = DataTransfer.parse(csv, into: AppData())
        XCTAssertEqual(r.txns.count, 2)
        XCTAssertEqual(r.txns[0].kind, .expense)
        XCTAssertEqual(r.txns[0].amount, 15.9)
        XCTAssertEqual(r.txns[1].kind, .income)
    }

    func testBackupRoundTrip() throws {
        var d = AppData()
        d.settings.userName = "Тест"
        d.add(Txn(kind: .expense, amount: 1, currency: "EUR", accountID: nil))
        let url = try XCTUnwrap(DataTransfer.exportBackup(d))
        let restored = try XCTUnwrap(DataTransfer.restore(from: Data(contentsOf: url)))
        XCTAssertEqual(restored.settings.userName, "Тест")
        XCTAssertEqual(restored.txns.count, 1)
    }

    func testCleanMerchantStripsTails() {
        XCTAssertEqual(AppData.cleanMerchant("MEGA IMAGE 0123"), "Mega Image")
        XCTAssertEqual(AppData.cleanMerchant("POS Lidl *4417"), "Lidl")
        XCTAssertEqual(AppData.cleanMerchant("Glovo 2026-08-31 12:22:40"), "Glovo")
        XCTAssertEqual(AppData.cleanMerchant("Lidl"), "Lidl")
        XCTAssertEqual(AppData.cleanMerchant("7"), "7")
    }

    func testMedianIgnoresOutlier() {
        XCTAssertEqual(Stats.median([30, 40, 5454]), 40)
        XCTAssertEqual(Stats.median([10, 20]), 15)
        XCTAssertNil(Stats.median([]))
    }

    func testDebtNetting() {
        var d = AppData()
        d.debts = [Debt(person: "Ana", iOwe: false, amount: 80, currency: "EUR", note: "", date: Date()),
                   Debt(person: "ana", iOwe: true, amount: 30, currency: "EUR", note: "", date: Date()),
                   Debt(person: "Bob", iOwe: true, amount: 10, currency: "EUR", note: "", date: Date())]
        XCTAssertEqual(d.debtNets.count, 1)
        XCTAssertEqual(d.debtNets.first?.net ?? 0, 50, accuracy: 0.001)
    }

    func testRecurringGuessNeedsThreeSteadyMonths() {
        var d = AppData()
        let cal = Calendar.current
        for m in 1...3 {
            var c = cal.dateComponents([.year, .month], from: cal.date(byAdding: .month, value: -m, to: Date())!)
            c.day = 7
            d.txns.append(Txn(kind: .expense, amount: 9.99, currency: "EUR", merchant: "TestStream", date: cal.date(from: c)!))
        }
        d.txns.append(Txn(kind: .expense, amount: 30, currency: "EUR", merchant: "Shop", date: Date()))
        let g = d.recurringGuesses.filter { $0.title == "TestStream" }
        XCTAssertEqual(g.count, 1)
        XCTAssertEqual(g.first?.day, 7)
        XCTAssertTrue((g.first?.next ?? .distantPast) >= cal.startOfDay(for: Date()))
        XCTAssertTrue(d.recurringGuesses.filter { $0.title == "Shop" }.isEmpty)
    }

    func testPriceChangeDetected() {
        var d = AppData()
        d.recurring = [RecurringPayment(name: "Stream", amount: 10, currency: "EUR", nextDate: Date().addingTimeInterval(86_400 * 10))]
        XCTAssertTrue(d.priceChanges.isEmpty)
        d.txns.append(Txn(kind: .expense, amount: 12, currency: "EUR", merchant: "STREAM.COM", date: Date()))
        XCTAssertEqual(d.priceChanges.first?.new ?? 0, 12, accuracy: 0.001)
    }

    func testImportTwin() {
        var d = AppData()
        d.txns.append(Txn(kind: .expense, amount: 5.5, currency: "EUR", merchant: "Cafe", date: Date(), source: .applePay))
        XCTAssertTrue(d.hasImportTwin(amount: 5.5, source: .bank))
        XCTAssertFalse(d.hasImportTwin(amount: 5.5, source: .applePay))
        XCTAssertFalse(d.hasImportTwin(amount: 7, source: .bank))
    }

    func testDebtPhrase() {
        let a = DebtPhrase.parse("Андрей должен мне 50")
        XCTAssertEqual(a?.person, "Андрей"); XCTAssertEqual(a?.amount, 50); XCTAssertEqual(a?.iOwe, false)
        let b = DebtPhrase.parse("я должен Маше 300")
        XCTAssertEqual(b?.person, "Маше"); XCTAssertEqual(b?.iOwe, true)
        XCTAssertNil(DebtPhrase.parse(""))
    }

    func testSmartQuery() {
        if case .over(let n) = SmartQuery.parse(">50") { XCTAssertEqual(n, 50) } else { XCTFail() }
        if case .under(let n) = SmartQuery.parse("<10,5") { XCTAssertEqual(n, 10.5) } else { XCTFail() }
        if case .text = SmartQuery.parse("lidl") {} else { XCTFail() }
    }
}

final class SymbolTests: XCTestCase {
    func testEmojiIcon() {
        XCTAssertTrue("🍕".isEmojiIcon)
        XCTAssertTrue("✈️".isEmojiIcon)
        XCTAssertTrue("🏋️".isEmojiIcon)
        XCTAssertFalse("cart.fill".isEmojiIcon)
        XCTAssertFalse("star".isEmojiIcon)
        XCTAssertFalse("".isEmojiIcon)
        XCTAssertFalse("7".isEmojiIcon)
    }
}
