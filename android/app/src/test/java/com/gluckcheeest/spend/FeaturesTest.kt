package com.gluckcheeest.spend

import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.screens.Csv
import com.gluckcheeest.spend.ui.screens.GoalGuess
import com.gluckcheeest.spend.ui.screens.contribute
import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate

class FeaturesTest {
    private val cats = listOf(
        SpendCategory("cafe", "Кафе", "fork", 0xFB923C),
        SpendCategory("cafe.coffee", "Кофе", "coffee", 0xFB923C, "cafe"),
        SpendCategory("transport.taxi", "Такси", "car", 0x60A5FA),
        SpendCategory("in.salary", "Зарплата", "cash", 0x34D399, kind = TxKind.income),
    )
    private val now = LocalDate.now().atTime(12, 0).atZone(zone).toInstant().toEpochMilli()
    private val data = AppData(categories = cats, txns = listOf(
        Txn(amount = 4.0, currency = "EUR", categoryID = "cafe.coffee", merchant = "Starbucks", date = now),
        Txn(amount = 6.0, currency = "EUR", categoryID = "cafe.coffee", merchant = "Starbucks", date = now),
        Txn(amount = 20.0, currency = "EUR", categoryID = "transport.taxi", merchant = "Bolt", date = now),
        Txn(kind = TxKind.income, amount = 1000.0, currency = "EUR", categoryID = "in.salary", date = now),
    ))

    @Test fun askCategory() {
        val q = AskEngine.parse("Сколько я трачу на кофе в этом месяце?", data)
        assertEquals("cafe.coffee", q.categoryID)
        assertEquals(AskQuery.Range.thisMonth, q.range)
        assertEquals(10.0, AskEngine.answer(q, data).amount, 0.001)
    }

    @Test fun askMerchantCountEnglish() {
        val q = AskEngine.parse("How many times did I take Bolt this month?", data)
        assertEquals(AskQuery.Metric.count, q.metric)
        assertEquals("Bolt", q.merchant)
        assertEquals(1, AskEngine.answer(q, data).count)
    }

    @Test fun askIncomeAndTop() {
        assertEquals(1000.0, AskEngine.answer(AskEngine.parse("Сколько я заработал в этом месяце?", data), data).amount, 0.001)
        val top = AskEngine.answer(AskEngine.parse("Куда уходит больше всего денег?", data), data)
        assertEquals(AskQuery.Metric.top, top.query.metric)
        assertEquals(2, top.rows.size)
    }

    @Test fun receipt() {
        val r = ReceiptParser.parse(listOf("S.C. LIDL ROMANIA S.R.L.", "CIF RO123", "LAPTE 1L 6,49", "PAINE 3,20", "Reducere Lidl Plus -1,00", "TOTAL 8,69", "CARD 8,69", "24.11.2026 14:05"))
        assertEquals(8.69, r.total!!, 0.001)
        assertEquals("Lidl Romania", r.merchant)
        assertEquals(2, r.items.size)
        assertEquals(1.0, r.discount!!, 0.001)
        assertEquals(LocalDate.of(2026, 11, 24), r.date!!.toDate())
    }

    @Test fun bankSms() {
        val r = BankSms.parse("Plata card *4417 12,50 EUR LIDL ROMANIA 26.11.2026 14:05")!!
        assertEquals(12.5, r.amount, 0.001)
        assertEquals("EUR", r.currency)
        assertEquals("Lidl Romania", r.merchant)
        assertFalse(r.income)
    }

    @Test fun loanMath() {
        val a = loan(12_000.0, 12.0, 12)
        assertEquals(1066.19, a.monthly, 0.01)
        val b = loan(12_000.0, 0.0, 12, annuity = false)
        assertEquals(1000.0, b.monthly, 0.001)
        assertEquals(0.0, b.overpay, 0.001)
    }

    @Test fun familyShares() {
        val d = data.copy(txns = data.txns.map { if (it.merchant == "Bolt") it.copy(shared = true) else it },
            family = FamilyState(enabled = true, myName = "A", members = listOf("B"), feed = listOf(FamilyTxn(author = "B", title = "x", amount = 60.0, currency = "EUR", date = now))))
        val moves = FamilyMath.moves(d, "A", d.budgetSpan)
        assertEquals(1, moves.size)
        assertEquals("A", moves[0].from); assertEquals("B", moves[0].to)
        assertEquals(20.0, moves[0].amount, 0.01)
        val w = FamilyMath.weights(d.copy(family = d.family.copy(shareMode = 1, incomes = mapOf("A" to 3000.0, "B" to 1000.0))), listOf("A", "B"))
        assertEquals(0.75, w["A"]!!, 0.001)
    }

    @Test fun csvImport() {
        val added = Csv.import("date;amount;currency;merchant\n2026-11-02;-12,40;EUR;Bolt\n2026-11-03;3,90;EUR;Starbucks", data)
        assertEquals(2, added.size)
        assertEquals("transport.taxi", added[0].categoryID)
        assertEquals(12.4, added[0].amount, 0.001)
    }

    @Test fun ratesMerge() {
        val ecb = FXService.parse("""{"amount":1.0,"base":"EUR","rates":{"USD":1.05,"RON":4.97,"XYZ":2.0}}""")
        val m = FXService.merge(ecb, mapOf("UAH" to 44.0, "USD" to 1.10))!!
        assertEquals(1.05, m["USD"]!!, 0.0001)
        assertEquals(44.0, m["UAH"] ?: 44.0, 0.0001)
        assertNull(m["XYZ"])
        assertEquals(1.0, m["EUR"]!!, 0.0)
        assertNull(FXService.merge(null, null))
    }

    @Test fun goalIconGuess() {
        assertEquals("plane", GoalGuess.guess("Отпуск в Японии")?.first)
        assertEquals("shield", GoalGuess.guess("Emergency fund")?.first)
        assertEquals("car", GoalGuess.guess("Mașină nouă")?.first)
        assertEquals("house", GoalGuess.guess("Своё жильё")?.first)
        assertNull(GoalGuess.guess("Синтезатор"))
        assertEquals("С", GoalGuess.letter("  синтезатор"))
    }

    @Test fun goalContribute() {
        val g = Goal(name = "x", target = 100.0, currency = "EUR")
        val store = SpendStore.memory(data.copy(goals = listOf(g)))
        store.contribute(g.id, 70.0)
        store.contribute(g.id, -100.0)
        store.contribute(g.id, 100.0)
        val after = store.value.goals[0]
        assertEquals(100.0, after.saved, 0.001)
        assertEquals(listOf(70.0, -70.0, 100.0), after.steps.map { it.amount })
        assertTrue(after.isReached)
    }

    @Test fun statementScreenshot() {
        val now = LocalDate.of(2026, 12, 24)
        val lines = listOf("Total spent in October", "$3 032,02", "Yesterday -456 zł", "DOZO Asia Food &...", "456 zł", "Bank of America", "Restaurants")
        val rows = StatementParser.parse(lines, now)
        assertEquals(1, rows.size)
        assertEquals("DOZO Asia Food &", rows[0].merchant)
        assertEquals(456.0, rows[0].amount, 0.001)
        assertEquals("PLN", rows[0].currency)
        assertEquals(now.minusDays(1), rows[0].date)
        assertTrue(rows[0].hint.contains("Restaurants"))
        assertTrue(StatementParser.looksLikeStatement(lines, rows))
    }

    @Test fun statementRows() {
        val now = LocalDate.of(2026, 12, 24)
        val rows = StatementParser.parse(listOf("24 декабря", "Pingo Doce −45,90 €", "Зарплата +3 200,00 €", "22.12.2026", "Maison du café 12,50 €", "Bolt", "−12,50 €"), now)
        assertEquals(listOf("Pingo Doce", "Зарплата", "Maison du café", "Bolt"), rows.map { it.merchant })
        assertTrue(rows[1].income)
        assertEquals(3200.0, rows[1].amount, 0.001)
        assertEquals(22, rows[2].date?.dayOfMonth)
        val receipt = listOf("S.C. LIDL ROMANIA S.R.L.", "Lapte 6,49", "Paine 3,20", "TOTAL 9,69")
        assertFalse(StatementParser.looksLikeStatement(receipt, StatementParser.parse(receipt)))
    }

    @Test fun statementSubtitles() {
        val rows = StatementParser.parse(listOf("Вчера −58,40 €", "Pingo Doce", "Карта ·· 4417 · Продукты", "45,90 €", "Bolt", "Такси", "−12,50 €"),
            LocalDate.of(2026, 12, 24), listOf("Такси", "Продукты"))
        assertEquals(listOf("Pingo Doce", "Bolt"), rows.map { it.merchant })
        assertEquals("Такси", rows[1].hint)
    }
}
