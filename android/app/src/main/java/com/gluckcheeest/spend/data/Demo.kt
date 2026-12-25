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

        val dogPet = Pet(name = ctx.getString(R.string.demo_pet_dog), species = PetSpecies.dog)
        val catPet = Pet(name = ctx.getString(R.string.demo_pet_cat), species = PetSpecies.cat, colorHex = 0xA78BFA)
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
            Goal(name = ctx.getString(R.string.demo_goal_cushion), target = 6_000.0, saved = 3_000.0, currency = "EUR", icon = "shield", colorHex = 0x34D399,
                deadline = at(today.plusMonths(10), 9), steps = (1..5).map { GoalStep(600.0, at(today.minusMonths(it.toLong()), 10)) }),
            Goal(name = ctx.getString(R.string.demo_goal_trip), target = 3_200.0, saved = 1_300.0, currency = "EUR", icon = "plane", colorHex = 0x38BDF8,
                deadline = at(today.plusMonths(6), 9), steps = listOf(GoalStep(800.0, at(today.minusDays(40), 10)), GoalStep(500.0, at(today.minusDays(9), 10)))),
        )
        val debts = listOf(
            Debt(person = "Max", iOwe = false, amount = 50.0, currency = "EUR", note = ctx.getString(R.string.demo_debt_note)),
            Debt(person = ctx.getString(R.string.demo_family_name), iOwe = true, amount = 20.0, currency = "EUR"),
        )
        val pets = listOf(dogPet, catPet)

        var d = base.copy(
            accounts = listOf(card, cash, savings), txns = txns, recurring = recurring, goals = goals, debts = debts, pets = pets,
            settings = base.settings.copy(userName = ctx.getString(R.string.demo_me), onboarded = true,
                categoryLimits = mapOf("cafe" to 220.0, "transport" to 180.0, "food" to 450.0)),
        )
        // Остальные разделы: поездка, семья, привычка, шаблоны, правила, хотелки, покупки, гарантии, карты, активы, цены.
        val trip = Trip(name = ctx.getString(R.string.demo_trip), flag = "🇵🇹", currency = "EUR", budget = 600.0, start = at(today.minusDays(2), 8), end = at(today.plusDays(3), 20))
        val tripTxns = listOf(
            Txn(amount = 38.0, currency = "EUR", accountID = card.id, categoryID = "cafe", merchant = "Majestic Café", date = at(today.minusDays(1), 13), tripID = trip.id, tags = listOf("porto")),
            Txn(amount = 96.0, currency = "EUR", accountID = card.id, categoryID = "travel", merchant = "Airbnb", date = at(today.minusDays(2), 15), tripID = trip.id, tags = listOf("porto")),
            Txn(amount = 14.5, currency = "EUR", accountID = card.id, categoryID = "transport.taxi", merchant = "Bolt", date = at(today, 9), tripID = trip.id),
            Txn(amount = 62.3, currency = "EUR", accountID = card.id, categoryID = "food.super", merchant = "Continente", date = at(today.minusDays(3), 18), shared = true),
            Txn(amount = 41.0, currency = "EUR", accountID = card.id, categoryID = "home.utilities", merchant = "EDP", date = at(today.minusDays(6), 11), shared = true, tags = listOf(ctx.getString(R.string.demo_tag_home))),
            Txn(amount = 29.0, currency = "EUR", accountID = card.id, categoryID = "bills.subs", merchant = "Figma", date = at(today.minusDays(5), 10), tags = listOf(ctx.getString(R.string.demo_tag_business))),
        )
        val maria = ctx.getString(R.string.demo_family_name)
        val me = ctx.getString(R.string.demo_me)
        d = d.copy(
            txns = d.txns + tripTxns, trips = listOf(trip),
            family = FamilyState(enabled = true, name = "Embera", myName = me, members = listOf(maria), incomes = mapOf(me to 3_650.0, maria to 2_900.0),
                feed = listOf(FamilyTxn(author = maria, title = ctx.getString(R.string.demo_family_txn), amount = 78.4, currency = "EUR", date = at(today.minusDays(1), 19)),
                    FamilyTxn(author = maria, title = "Pingo Doce", amount = 23.9, currency = "EUR", date = at(today.minusDays(4), 18)))),
            trackers = listOf(Tracker(name = ctx.getString(R.string.demo_tracker), dailyCost = 6.0, currency = "EUR", start = at(today.minusDays(23), 9))),
            templates = listOf(Template(name = ctx.getString(R.string.demo_tpl_coffee), amount = 3.9, currency = "EUR", categoryID = "cafe.coffee"),
                Template(name = ctx.getString(R.string.demo_metro), amount = 2.07, currency = "EUR", categoryID = "transport.public")),
            rules = listOf(Rule(contains = "Bolt", categoryID = "transport.taxi"), Rule(contains = "Zooplus", categoryID = "pets"), Rule(contains = "Revolut", ignore = true)),
            wishlist = listOf(WishItem(name = ctx.getString(R.string.demo_wish1), price = 249.0, currency = "EUR", added = at(today.minusDays(12), 10)),
                WishItem(name = ctx.getString(R.string.demo_wish2), price = 420.0, currency = "EUR", added = at(today.minusDays(33), 10))),
            shopping = listOf(ShopItem(name = ctx.getString(R.string.demo_shop1), price = 1.19, checked = true), ShopItem(name = ctx.getString(R.string.demo_shop2), price = 1.6, checked = true),
                ShopItem(name = ctx.getString(R.string.demo_shop3), price = 8.9), ShopItem(name = ctx.getString(R.string.demo_shop4), price = 2.4, qty = 2)),
            warranties = listOf(Warranty(name = ctx.getString(R.string.demo_warranty1), shop = "Worten", bought = at(today.minusMonths(7), 12), price = 1_190.0),
                Warranty(name = ctx.getString(R.string.demo_warranty2), shop = "Fnac", bought = at(today.minusMonths(23), 12), price = 199.0)),
            loyalty = listOf(LoyaltyCard(name = "Pingo Doce", code = "2900123456785", format = "EAN_13", colorHex = 0x34D399),
                LoyaltyCard(name = "Continente", code = "4006381333931", format = "EAN_13", colorHex = 0xF87171), LoyaltyCard(name = "Fnac", code = "FNC77120034", colorHex = 0xFBBF24)),
            assets = listOf(Asset(name = ctx.getString(R.string.demo_asset1), kind = AssetKind.deposit, value = 5_240.0, invested = 5_000.0, currency = "EUR"),
                Asset(name = ctx.getString(R.string.demo_asset2), kind = AssetKind.stocks, value = 3_870.0, invested = 3_400.0, currency = "EUR")),
            prices = (0 until 4).flatMap { m -> listOf(
                PricePoint(ctx.getString(R.string.demo_shop1), "Lidl", 1.05 + m * 0.05, "EUR", at(today.minusDays((95 - m * 28).toLong()), 18)),
                PricePoint(ctx.getString(R.string.demo_shop1), "Pingo Doce", 1.19 + m * 0.04, "EUR", at(today.minusDays((92 - m * 28).toLong()), 18)),
                PricePoint(ctx.getString(R.string.demo_shop3), "Continente", 8.4 + m * 0.2, "EUR", at(today.minusDays((89 - m * 28).toLong()), 18)),
            ) },
            history = tripTxns.map { HistoryEvent(date = it.date, action = "added", title = it.title, amount = it.amount, currency = it.currency) }.sortedByDescending { it.date },
            settings = d.settings.copy(activeTripID = trip.id, hourlyRate = 22.0, businessTag = ctx.getString(R.string.demo_tag_business)),
        )
        // Бюджет демо всегда в графике — спокойное состояние на любую дату.
        val expected = d.expectedShare.coerceAtLeast(0.25)
        val budget = maxOf(1500.0, kotlin.math.ceil(d.spentThisMonth / expected / 0.9 / 100) * 100)
        d = d.copy(settings = d.settings.copy(monthlyBudget = budget))
        return d
    }
}
