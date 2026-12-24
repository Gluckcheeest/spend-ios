package com.gluckcheeest.spend.logic

import com.gluckcheeest.spend.data.*
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import kotlin.math.abs
import kotlin.math.pow

/** Разбор чека по строкам распознанного текста: итог, магазин, дата, позиции, скидка. Тот же подход, что в iOS. */
object ReceiptParser {
    data class Item(val name: String, val amount: Double)
    data class Result(val total: Double?, val merchant: String?, val date: Long?, val items: List<Item>, val discount: Double?, val candidates: List<Double>)

    private val money = Regex("""(-?\d{1,5}(?:[ .]\d{3})*[.,]\d{2})(?!\d)""")
    private val totalWords = listOf("total", "итого", "итог", "сумма", "summa", "suma", "к оплате", "total de plata", "de plata", "bancar", "card", "subtotal", "до сплати", "разом", "барлығы")
    private val skipWords = listOf("tva", "vat", "ндс", "rest", "сдача", "rest de plata", "numerar", "change", "cash", "наличными", "pdv", "iva")
    private val discountWords = listOf("reducere", "discount", "скидка", "знижка", "remise", "descuento", "rabat", "lidl plus", "economisit", "сэконом")

    fun parse(lines: List<String>): Result {
        val clean = lines.map { it.trim() }.filter { it.isNotEmpty() }
        val amounts = clean.flatMap { l -> money.findAll(l).mapNotNull { AmountParser.parse(it.value) }.toList() }
        // Итог: число в строке со словом «итого/total» или сразу после неё.
        var total: Double? = null
        for ((i, l) in clean.withIndex()) {
            val low = l.lowercase()
            if (totalWords.any { low.startsWith(it) || low.contains(" $it") || low.contains("$it ") } && skipWords.none { low.contains(it) } && discountWords.none { low.contains(it) }) {
                total = money.findAll(l).lastOrNull()?.let { AmountParser.parse(it.value) }
                    ?: clean.getOrNull(i + 1)?.let { n -> money.find(n)?.let { AmountParser.parse(it.value) } }
                if (total != null) break
            }
        }
        if (total == null) total = amounts.filter { it > 0 }.maxOrNull()

        // Магазин: первая строка с буквами, без цифр-реквизитов; «S.C. LIDL ROMANIA S.R.L.» → «Lidl Romania».
        val merchant = clean.take(5).firstOrNull { l -> l.count { it.isLetter() } >= 3 && money.find(l) == null && !l.lowercase().startsWith("cif") }
            ?.replace(Regex("""(?i)\b(s\.?c\.?|s\.?r\.?l\.?|s\.?a\.?|ооо|оао|зао|ип|тов|llc|ltd|gmbh)\b"""), "")
            ?.replace(Regex("""[^\p{L}\p{N} &'-]"""), " ")?.trim()?.replace(Regex("\\s+"), " ")
            ?.split(" ")?.joinToString(" ") { w -> w.lowercase().replaceFirstChar { it.titlecase() } }
            ?.takeIf { it.isNotBlank() }

        // Дата: 24.11.2026 / 2026-11-24 / 24/11/26 и время рядом.
        var date: Long? = null
        for (l in clean) {
            val m = Regex("""(\d{4})-(\d{2})-(\d{2})""").find(l) ?: Regex("""(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})""").find(l)
            if (m != null) {
                val g = m.groupValues
                val (dd, mm, yy) = if (g[1].length == 4) Triple(g[3].toInt(), g[2].toInt(), g[1].toInt()) else Triple(g[1].toInt(), g[2].toInt(), g[3].toInt().let { if (it < 100) 2000 + it else it })
                val t = Regex("""(\d{1,2}):(\d{2})""").find(l)?.let { LocalTime.of(it.groupValues[1].toInt().coerceIn(0, 23), it.groupValues[2].toInt().coerceIn(0, 59)) } ?: LocalTime.NOON
                runCatching { date = LocalDateTime.of(LocalDate.of(yy, mm, dd), t).atZone(zone).toInstant().toEpochMilli() }
                if (date != null) break
            }
        }

        // Скидка: строки со словами скидки или «сэкономили».
        var discount = 0.0
        for (l in clean) {
            val low = l.lowercase()
            if (discountWords.any { low.contains(it) }) money.findAll(l).lastOrNull()?.let { AmountParser.parse(it.value) }?.let { v ->
                if (low.contains("economisit") || low.contains("сэконом")) discount = maxOf(discount, abs(v)) else discount += abs(v)
            }
        }
        discount = (discount * 100).let { kotlin.math.round(it) } / 100

        // Позиции: «Название 6,49» до итога, без служебных строк.
        val items = mutableListOf<Item>()
        for (l in clean) {
            val low = l.lowercase()
            if (totalWords.any { low.startsWith(it) }) break
            if (skipWords.any { low.contains(it) } || discountWords.any { low.contains(it) }) continue
            val m = money.findAll(l).lastOrNull() ?: continue
            val name = l.substring(0, m.range.first).replace(Regex("""[\d*xX×.,]+\s*$"""), "").trim()
            val v = AmountParser.parse(m.value) ?: continue
            if (name.count { it.isLetter() } >= 2 && v > 0 && (total == null || v <= total!! + 0.001)) items += Item(name.lowercase().replaceFirstChar { it.titlecase() }, v)
        }
        return Result(total, merchant, date, items, discount.takeIf { it > 0 }, amounts)
    }
}

/** Разбор SMS банка: «Plata card *4417 12,50 EUR LIDL ROMANIA 26.11.2026 14:05». */
object BankSms {
    data class Result(val amount: Double, val currency: String?, val merchant: String, val income: Boolean)

    fun parse(text: String): Result? {
        val m = Regex("""(\d{1,6}(?:[ .]\d{3})*[.,]\d{2})\s*([A-Z]{3}|lei|руб|грн|€|\$)?""").find(text) ?: return null
        val amount = AmountParser.parse(m.groupValues[1]) ?: return null
        val cur = m.groupValues[2].takeIf { it.isNotBlank() }?.let { AmountParser.currency(it) ?: it.uppercase().takeIf { c -> c.length == 3 } }
        val after = text.substring(m.range.last + 1).replace(Regex("""\d{1,2}[./]\d{1,2}[./]\d{2,4}.*"""), "").trim()
        val merchant = after.split(Regex("""[,;.]""")).first().trim().split(" ").take(3).joinToString(" ") { w -> w.lowercase().replaceFirstChar { it.titlecase() } }
        val low = text.lowercase()
        val income = listOf("incasare", "зачислен", "поступлен", "credit", "received", "зарахован", "транзакция зачисл").any { low.contains(it) }
        return Result(amount, cur, merchant, income)
    }
}

// MARK: - Прогноз, итоги года, кредит, поездки, семья, привычки

data class Forecast(val spentSoFar: Double, val projected: Double, val usual: Double, val upcoming: Double)

/** Прогноз на конец месяца: темп этого месяца + ожидаемые платежи, сравнение с обычным месяцем (медиана трёх). */
fun AppData.forecast(): Forecast {
    val s = budgetSpan
    val spent = spent(s)
    val share = expectedShare.coerceAtLeast(0.05)
    val upcoming = recurring.filter { it.active && it.nextDate in System.currentTimeMillis() until s.end }.sumOf { convert(it.amount, it.currency) }
    val pace = (spent - upcoming.coerceAtMost(spent)) / share
    val today = LocalDate.now()
    val past = (1..3).map { spent(Period.month.span(today.minusMonths(it.toLong()))) }.filter { it > 0 }.sorted()
    val usual = past.getOrNull(past.size / 2) ?: 0.0
    return Forecast(spent, maxOf(spent, pace + upcoming), usual, upcoming)
}

data class YearRecap(val year: Int, val spent: Double, val earned: Double, val count: Int, val topCategory: SpendCategory?, val topMerchant: String?,
                     val biggest: Txn?, val busiestMonth: Int?, val calmDays: Int)

fun AppData.yearRecap(year: Int = LocalDate.now().year): YearRecap {
    val s = Period.year.span(LocalDate.of(year, 1, 1))
    val ex = items(s)
    val byMonth = ex.groupBy { it.date.toDate().monthValue }.mapValues { e -> e.value.sumOf { base(it) } }
    val daysWithSpend = ex.map { it.date.toDate() }.toSet().size
    val daysSoFar = if (year == LocalDate.now().year) LocalDate.now().dayOfYear else LocalDate.of(year, 12, 31).dayOfYear
    return YearRecap(year, spent(s), earned(s), ex.size, byCategory(s).firstOrNull()?.category, byMerchant(s).firstOrNull()?.name,
        ex.maxByOrNull { base(it) }, byMonth.maxByOrNull { it.value }?.key, (daysSoFar - daysWithSpend).coerceAtLeast(0))
}

data class Loan(val monthly: Double, val total: Double, val overpay: Double, val schedule: List<Double>)

/** Аннуитет или убывающий платёж. */
fun loan(principal: Double, ratePercent: Double, months: Int, annuity: Boolean = true): Loan {
    if (principal <= 0 || months <= 0) return Loan(0.0, 0.0, 0.0, emptyList())
    val r = ratePercent / 100 / 12
    return if (annuity) {
        val m = if (r == 0.0) principal / months else principal * r * (1 + r).pow(months) / ((1 + r).pow(months) - 1)
        Loan(m, m * months, m * months - principal, List(months) { m })
    } else {
        val body = principal / months
        val sched = List(months) { i -> body + (principal - body * i) * r }
        Loan(sched.first(), sched.sum(), sched.sum() - principal, sched)
    }
}

fun AppData.tripSpent(t: Trip): Double = txns.filter { it.tripID == t.id && it.kind == TxKind.expense && !it.excluded }.sumOf { convert(it.amount, it.currency, t.currency) }

fun Tracker.days(now: Long = System.currentTimeMillis()): Int = ((now - start) / 86_400_000L).toInt().coerceAtLeast(0)
fun Tracker.saved(now: Long = System.currentTimeMillis()): Double = days(now) * dailyCost
fun Tracker.nextMilestone(now: Long = System.currentTimeMillis()): Int = listOf(1, 3, 7, 14, 30, 60, 90, 180, 365, 730).firstOrNull { it > days(now) } ?: (days(now) / 365 + 1) * 365

/** Семья: кто сколько заплатил за общие траты, доли и кто кому переводит. */
object FamilyMath {
    fun members(d: AppData, me: String): List<String> = (listOf(me) + d.family.members + d.family.feed.map { it.author }).filter { it.isNotBlank() }.distinct()

    fun paid(d: AppData, me: String, s: Span): Map<String, Double> {
        val m = mutableMapOf<String, Double>()
        d.txns.filter { it.shared && it.kind == TxKind.expense && !it.excluded && it.date in s }.forEach { m[me] = (m[me] ?: 0.0) + d.base(it) }
        d.family.feed.filter { it.date in s }.forEach { m[it.author] = (m[it.author] ?: 0.0) + d.convert(it.amount, it.currency) }
        return m
    }

    fun weights(d: AppData, members: List<String>): Map<String, Double> {
        val eq = members.associateWith { 1.0 / members.size.coerceAtLeast(1) }
        return when (d.family.shareMode) {
            1 -> { val inc = members.associateWith { d.family.incomes[it] ?: 0.0 }; val sum = inc.values.sum()
                if (sum <= 0 || inc.values.any { it <= 0 }) eq else inc.mapValues { it.value / sum } }
            2 -> { val p = members.associateWith { (d.family.percents[it] ?: (100.0 / members.size)).coerceAtLeast(0.0) }; val sum = p.values.sum()
                if (sum <= 0) eq else p.mapValues { it.value / sum } }
            else -> eq
        }
    }

    fun moves(d: AppData, me: String, s: Span): List<FairShare.Move> {
        val ms = members(d, me)
        val paid = paid(d, me, s)
        val total = paid.values.sum()
        val w = weights(d, ms)
        return FairShare.settle(ms.map { it to (paid[it] ?: 0.0) - total * (w[it] ?: 0.0) })
    }
}

/** Цены товаров: последняя цена, изменение за 3 месяца, где дешевле. */
data class PriceInfo(val item: String, val last: PricePoint, val change: Double?, val cheapest: Pair<String, Double>?, val points: List<PricePoint>)

fun AppData.priceInfo(): List<PriceInfo> = prices.groupBy { it.item.lowercase() }.map { (_, ps) ->
    val sorted = ps.sortedBy { it.date }
    val last = sorted.last()
    val old = sorted.firstOrNull { it.date >= last.date - 90L * 86_400_000 }
    val change = old?.takeIf { it !== last && it.price > 0 }?.let { (last.price - it.price) / it.price * 100 }
    val cheapest = sorted.groupBy { it.shop }.mapValues { e -> e.value.last().price }.minByOrNull { it.value }?.toPair()
    PriceInfo(last.item, last, change, cheapest, sorted)
}.sortedByDescending { it.last.date }

/** Календарь платежей месяца: день → платежи. */
fun AppData.paymentsByDay(month: LocalDate): Map<Int, List<RecurringPayment>> {
    val s = Period.month.span(month)
    val out = mutableMapOf<Int, MutableList<RecurringPayment>>()
    for (r in recurring.filter { it.active }) {
        val step = r.months.coerceAtLeast(1).toLong()
        var d = r.nextDate.toDate()
        while (d.startMillis() >= s.start) d = d.minusMonths(step)
        while (d.startMillis() < s.end) {
            if (d.startMillis() >= s.start) out.getOrPut(d.dayOfMonth) { mutableListOf() } += r
            d = d.plusMonths(step)
        }
    }
    return out
}

val AppData.tags: List<Pair<String, Int>> get() = txns.flatMap { it.tags }.groupingBy { it }.eachCount().toList().sortedByDescending { it.second }
