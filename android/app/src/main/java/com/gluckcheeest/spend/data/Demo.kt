package com.gluckcheeest.spend.data

import android.content.Context
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.logic.*
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import kotlin.random.Random

/** Демо-данные для снимков и «Посмотреть на примере»: вымышленные люди и места (Лиссабон, Порту). */
object Demo {
    fun data(ctx: Context): AppData {
        val base = Defaults.fresh(ctx)
        val card = base.accounts[0].copy(initialBalance = 9_000.0)
        val cash = base.accounts[1].copy(initialBalance = 420.0)
        val savings = Account(name = ctx.getString(R.string.account_savings), kind = AccountKind.savings, currency = "EUR", colorHex = 0xA78BFA, initialBalance = 4_500.0)
        val rnd = Random(7)
        val today = LocalDate.now()
        val zone = ZoneId.systemDefault()
        fun at(d: LocalDate, h: Int, m: Int = 0) = d.atTime(LocalTime.of(h, m)).atZone(zone).toInstant().toEpochMilli()

        val dogPet = Pet(name = "Бублик", species = PetSpecies.dog)
        val catPet = Pet(name = "Мира", species = PetSpecies.cat, colorHex = 0xA78BFA)
        val dog = dogPet.id; val cat = catPet.id
        val txns = mutableListOf<Txn>()
        // 3 месяца истории
        for (back in 0 until 92) {
            val d = today.minusDays(back.toLong())
            if (rnd.nextInt(10) < 8) txns += Txn(amount = listOf(3.2, 4.5, 3.9, 5.1).random(rnd), currency = "EUR", accountID = card.id, categoryID = "cafe.coffee", merchant = "Starbucks", date = at(d, 9, rnd.nextInt(50)))
            if (d.dayOfWeek.value in listOf(2, 5, 6)) txns += Txn(amount = (25..70).random(rnd) + 0.45, currency = "EUR", accountID = card.id, categoryID = "food.super", merchant = listOf("Pingo Doce", "Lidl", "Continente").random(rnd), date = at(d, 18, 20))
            if (rnd.nextInt(10) < 3) txns += Txn(amount = (8..18).random(rnd) + 0.9, currency = "EUR", accountID = card.id, categoryID = "transport.taxi", merchant = "Bolt", date = at(d, 21, 10))
            if (rnd.nextInt(10) < 3) txns += Txn(amount = (14..46).random(rnd) + 0.5, currency = "EUR", accountID = card.id, categoryID = "cafe", merchant = listOf("Café Luna", "Bistro 9", "Time Out Market").random(rnd), date = at(d, 13, 30))
            if (rnd.nextInt(12) == 0) txns += Txn(amount = (9..40).random(rnd) + 0.99, currency = "EUR", accountID = card.id, categoryID = "pets", merchant = listOf("Zooplus", "Fressnapf").random(rnd), date = at(d, 11),
                petIDs = listOf(listOf(dog), listOf(cat), listOf(dog, cat), emptyList()).random(rnd))
            if (rnd.nextInt(20) == 0) txns += Txn(amount = (30..120).random(rnd).toDouble(), currency = "EUR", accountID = card.id, categoryID = "shopping.clothes", merchant = "Zara", date = at(d, 16))
            if (rnd.nextInt(6) == 0) txns += Txn(amount = 2.07, currency = "EUR", accountID = cash.id, categoryID = "transport.public", merchant = ctx.getString(R.string.demo_metro), date = at(d, 8, 40))
            if (d.dayOfMonth == 1) {
                txns += Txn(amount = 950.0, currency = "EUR", accountID = card.id, categoryID = "home.rent", note = ctx.getString(R.string.cat_home_rent), date = at(d, 10))
                txns += Txn(kind = TxKind.income, amount = 3_200.0, currency = "EUR", accountID = card.id, categoryID = "in.salary", note = ctx.getString(R.string.cat_in_salary), date = at(d, 9))
            }
            if (d.dayOfMonth == 15) txns += Txn(kind = TxKind.income, amount = 450.0, currency = "EUR", accountID = card.id, categoryID = "in.freelance", note = ctx.getString(R.string.demo_freelance), date = at(d, 15))
            if (d.dayOfMonth == 10) txns += Txn(kind = TxKind.transfer, amount = 300.0, currency = "EUR", accountID = card.id, toAccountID = savings.id, date = at(d, 12))
        }
        // Сегодня — пара свежих трат
        txns += Txn(amount = 24.0, currency = "EUR", accountID = card.id, categoryID = "pets", merchant = "Vet Plus", date = at(today, 10, 5), petIDs = listOf(dog))

        val recurring = listOf(
            RecurringPayment(name = "Netflix", amount = 15.99, currency = "EUR", nextDate = at(today.plusDays(3), 9), colorHex = 0xE50914),
            RecurringPayment(name = "Spotify", amount = 10.99, currency = "EUR", nextDate = at(today.plusDays(9), 9), colorHex = 0x1DB954),
            RecurringPayment(name = ctx.getString(R.string.demo_gym), amount = 39.0, currency = "EUR", categoryID = "health.sport", nextDate = at(today.plusDays(1), 9), colorHex = 0xFB7185),
            RecurringPayment(name = ctx.getString(R.string.demo_power), amount = 42.0, currency = "EUR", categoryID = "home.utilities", nextDate = at(today.plusDays(14), 9), colorHex = 0xFBBF24, variable = true),
            RecurringPayment(name = "iCloud+", amount = 2.99, currency = "EUR", categoryID = "bills.subs", nextDate = at(today.plusDays(20), 9), colorHex = 0x60A5FA),
        )
        val goals = listOf(
            Goal(name = ctx.getString(R.string.demo_goal_cushion), target = 6_000.0, saved = 3_000.0, currency = "EUR", icon = "shield", colorHex = 0x34D399),
            Goal(name = ctx.getString(R.string.demo_goal_trip), target = 3_200.0, saved = 1_300.0, currency = "EUR", icon = "plane", colorHex = 0x38BDF8),
        )
        val debts = listOf(
            Debt(person = "Алекс", iOwe = false, amount = 50.0, currency = "EUR", note = ctx.getString(R.string.demo_debt_note)),
            Debt(person = "Мария", iOwe = true, amount = 20.0, currency = "EUR"),
        )
        val pets = listOf(dogPet, catPet)

        var d = base.copy(
            accounts = listOf(card, cash, savings), txns = txns, recurring = recurring, goals = goals, debts = debts, pets = pets,
            settings = base.settings.copy(userName = "Алекс", onboarded = true,
                categoryLimits = mapOf("cafe" to 220.0, "transport" to 180.0, "food" to 450.0)),
        )
        // Бюджет демо всегда в графике — спокойное состояние на любую дату.
        val expected = d.expectedShare.coerceAtLeast(0.25)
        val budget = maxOf(1500.0, kotlin.math.ceil(d.spentThisMonth / expected / 0.9 / 100) * 100)
        d = d.copy(settings = d.settings.copy(monthlyBudget = budget))
        return d
    }
}
