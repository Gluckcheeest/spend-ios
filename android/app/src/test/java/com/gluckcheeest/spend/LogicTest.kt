package com.gluckcheeest.spend

import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import org.junit.Assert.*
import org.junit.Test

class LogicTest {
    @Test fun amounts() {
        assertEquals(12.5, AmountParser.parse("12,50")!!, 0.001)
        assertEquals(4.5, AmountParser.parse("4.50 €")!!, 0.001)
        assertEquals(1234.56, AmountParser.parse("1.234,56")!!, 0.001)
        assertEquals(1234.56, AmountParser.parse("1,234.56")!!, 0.001)
        assertEquals(1200.0, AmountParser.parse("1 200")!!, 0.001)
        assertNull(AmountParser.parse("кофе"))
    }

    @Test fun currency() {
        assertEquals("RON", AmountParser.currency("25 lei"))
        assertEquals("EUR", AmountParser.currency("€4"))
        assertNull(AmountParser.currency("кофе 4"))
    }

    @Test fun phrase() {
        val items = PhraseParser.parse("кофе 4,50 и такси 12")
        assertEquals(2, items.size)
        assertEquals(4.5, items[0].amount, 0.001)
        assertEquals("кофе", items[0].text)
        assertEquals(12.0, items[1].amount, 0.001)
    }

    @Test fun calc() {
        assertEquals(15.5, Calc.evaluate("12+3.5")!!, 0.001)
        assertEquals(14.0, Calc.evaluate("2+3×4")!!, 0.001)
        assertEquals(20.0, Calc.evaluate("100÷4−5")!!, 0.001)
        assertEquals(0.0, Calc.evaluate("5÷0")!!, 0.001)
    }

    @Test fun keywords() {
        assertEquals("cafe.coffee", Keywords.category("Starbucks латте"))
        assertEquals("transport.taxi", Keywords.category("Bolt"))
    }

    @Test fun balancesAndTransfers() {
        val a = Account(name = "A", currency = "EUR", initialBalance = 100.0)
        val b = Account(name = "B", currency = "EUR")
        val d = AppData(accounts = listOf(a, b), txns = listOf(
            Txn(amount = 30.0, currency = "EUR", accountID = a.id),
            Txn(kind = TxKind.income, amount = 50.0, currency = "EUR", accountID = a.id),
            Txn(kind = TxKind.transfer, amount = 20.0, currency = "EUR", accountID = a.id, toAccountID = b.id),
        ))
        assertEquals(100.0, d.balance(a), 0.001)
        assertEquals(20.0, d.balance(b), 0.001)
        assertEquals(120.0, d.netWorth, 0.001)
        assertEquals(30.0, d.spentThisMonth, 0.001)
    }

    @Test fun conversion() {
        val d = AppData(rates = mapOf("EUR" to 1.0, "RON" to 5.0), txns = listOf(Txn(amount = 50.0, currency = "RON")))
        assertEquals(10.0, d.spentThisMonth, 0.001)
    }

    @Test fun fairShare() {
        val moves = FairShare.settle(listOf("A" to 60.0, "B" to -40.0, "C" to -20.0))
        assertEquals(2, moves.size)
        assertEquals(60.0, moves.sumOf { it.amount }, 0.001)
        assertTrue(moves.all { it.to == "A" })
    }

    @Test fun debtNets() {
        val d = AppData(debts = listOf(
            Debt(person = "Ana", iOwe = false, amount = 80.0, currency = "EUR"),
            Debt(person = "ana", iOwe = true, amount = 30.0, currency = "EUR"),
        ))
        assertEquals(1, d.debtNets().size)
        assertEquals(50.0, d.debtNets()[0].second, 0.001)
    }

    @Test fun pace() {
        val d = AppData(settings = AppSettings(monthlyBudget = 10.0), txns = listOf(Txn(amount = 50.0, currency = "EUR")))
        assertEquals(Pace.over, d.pace)
        assertEquals(Pace.calm, AppData(settings = AppSettings(monthlyBudget = 1e9)).pace)
    }

    @Test fun monthSpanStartDay() {
        val s = monthSpan(java.time.LocalDate.of(2026, 3, 5), 10)
        assertEquals(java.time.LocalDate.of(2026, 2, 10), s.start.toDate())
        assertEquals(java.time.LocalDate.of(2026, 3, 10), s.end.toDate())
    }

    @Test fun jsonRoundTrip() {
        val d = AppData(txns = listOf(Txn(amount = 1.5, currency = "EUR", merchant = "Café")))
        val s = SpendStore.json.encodeToString(AppData.serializer(), d)
        val back = SpendStore.json.decodeFromString(AppData.serializer(), s)
        assertEquals(d.txns, back.txns)
        // Старый файл без новых полей читается.
        val old = SpendStore.json.decodeFromString(AppData.serializer(), """{"txns":[{"amount":2,"currency":"EUR","unknown":1}]}""")
        assertEquals(1, old.txns.size)
    }
}
