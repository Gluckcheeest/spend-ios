package com.gluckcheeest.spend.logic

import com.gluckcheeest.spend.data.*
import java.text.NumberFormat
import java.time.*
import java.time.format.TextStyle
import java.util.Currency
import java.util.Locale
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt

/** Интервал времени [start, end) в миллисекундах. */
data class Span(val start: Long, val end: Long) {
    operator fun contains(t: Long) = t in start until end
    val duration: Long get() = end - start
}

val zone: ZoneId get() = ZoneId.systemDefault()
fun Long.toDate(): LocalDate = Instant.ofEpochMilli(this).atZone(zone).toLocalDate()
fun LocalDate.startMillis(): Long = atStartOfDay(zone).toInstant().toEpochMilli()

enum class Period { week, month, year }

fun Period.span(around: LocalDate, monthStart: Int = 1): Span = when (this) {
    Period.week -> { val s = around.with(DayOfWeek.MONDAY); Span(s.startMillis(), s.plusWeeks(1).startMillis()) }
    Period.month -> monthSpan(around, monthStart)
    Period.year -> { val s = around.withDayOfYear(1); Span(s.startMillis(), s.plusYears(1).startMillis()) }
}

/** Месяц бюджета с учётом дня начала (зарплата 10-го — месяц с 10-го по 9-е). */
fun monthSpan(around: LocalDate, startDay: Int = 1): Span {
    val d = startDay.coerceIn(1, 28)
    var s = around.withDayOfMonth(d)
    if (around.dayOfMonth < d) s = s.minusMonths(1)
    return Span(s.startMillis(), s.plusMonths(1).startMillis())
}

fun Period.shift(around: LocalDate, by: Int): LocalDate = when (this) {
    Period.week -> around.plusWeeks(by.toLong())
    Period.month -> around.plusMonths(by.toLong())
    Period.year -> around.plusYears(by.toLong())
}

fun Period.label(around: LocalDate, locale: Locale = Locale.getDefault()): String = when (this) {
    Period.week -> {
        val s = around.with(DayOfWeek.MONDAY); val e = s.plusDays(6)
        "${s.dayOfMonth} ${s.month.getDisplayName(TextStyle.SHORT, locale)} – ${e.dayOfMonth} ${e.month.getDisplayName(TextStyle.SHORT, locale)}"
    }
    Period.month -> around.month.getDisplayName(TextStyle.FULL_STANDALONE, locale).replaceFirstChar { it.titlecase(locale) } + " ${around.year}"
    Period.year -> around.year.toString()
}

// MARK: - Деньги

object Money {
    fun format(value: Double, currency: String, decimals: Boolean = true, locale: Locale = Locale.getDefault()): String {
        val f = NumberFormat.getCurrencyInstance(locale)
        runCatching { f.currency = Currency.getInstance(currency) }
        f.maximumFractionDigits = if (decimals) 2 else 0
        f.minimumFractionDigits = if (decimals) 2 else 0
        return f.format(value)
    }

    /** Целая часть и копейки отдельно — для крупной суммы с мелкими копейками. */
    fun split(value: Double, locale: Locale = Locale.getDefault()): Pair<String, String> {
        val f = NumberFormat.getNumberInstance(locale).apply { maximumFractionDigits = 0; isGroupingUsed = true }
        val whole = kotlin.math.floor(abs(value)).toLong()
        val cents = ((abs(value) - whole) * 100).roundToInt().coerceAtMost(99)
        val sep = java.text.DecimalFormatSymbols.getInstance(locale).decimalSeparator
        return (if (value < 0) "−" else "") + f.format(whole) to "$sep" + cents.toString().padStart(2, '0')
    }

    fun symbol(code: String, locale: Locale = Locale.getDefault()): String =
        runCatching { Currency.getInstance(code).getSymbol(locale) }.getOrDefault(code)

    fun short(value: Double, currency: String): String {
        val a = abs(value)
        val s = when {
            a >= 1_000_000 -> "%.1fM".format(value / 1_000_000)
            a >= 10_000 -> "%.0fk".format(value / 1_000)
            a >= 1_000 -> "%.1fk".format(value / 1_000)
            else -> "%.0f".format(value)
        }
        return "$s ${symbol(currency)}"
    }
}

// MARK: - Расчёты по данным

fun AppData.convert(amount: Double, from: String, to: String = settings.baseCurrency): Double {
    if (from == to) return amount
    val f = rates[from] ?: return amount
    val t = rates[to] ?: return amount
    return amount / f * t
}

fun AppData.base(t: Txn): Double = convert(t.amount, t.currency)

fun AppData.category(id: String?): SpendCategory? = categories.firstOrNull { it.id == id }
fun AppData.topCategory(id: String?): SpendCategory? {
    val c = category(id) ?: return null
    return c.parentID?.let { category(it) } ?: c
}
fun AppData.account(id: String?): Account? = accounts.firstOrNull { it.id == id }
val AppData.defaultAccount: Account? get() = accounts.firstOrNull { it.isDefault && !it.archived } ?: accounts.firstOrNull { !it.archived }

fun AppData.balance(a: Account): Double {
    var b = a.initialBalance
    for (t in txns) {
        when (t.kind) {
            TxKind.expense -> if (t.accountID == a.id) b -= t.amount
            TxKind.income -> if (t.accountID == a.id) b += t.amount
            TxKind.transfer -> {
                if (t.accountID == a.id) b -= t.amount
                if (t.toAccountID == a.id) b += t.toAmount ?: t.amount
            }
        }
    }
    return b
}

val AppData.netWorth: Double get() = accounts.filter { !it.archived }.sumOf { convert(balance(it), it.currency) }

fun AppData.items(span: Span, kind: TxKind = TxKind.expense): List<Txn> =
    txns.filter { it.kind == kind && !it.excluded && it.date in span }

fun AppData.spent(span: Span): Double = items(span).sumOf { base(it) }
fun AppData.earned(span: Span): Double = items(span, TxKind.income).sumOf { base(it) }

val AppData.budgetSpan: Span get() = monthSpan(LocalDate.now(), settings.monthStartDay)
val AppData.spentThisMonth: Double get() = spent(budgetSpan)
val AppData.todaySpan: Span get() = LocalDate.now().let { Span(it.startMillis(), it.plusDays(1).startMillis()) }
val AppData.spentToday: Double get() = spent(todaySpan)

/** Сколько дней осталось в месяце бюджета, включая сегодня. */
val AppData.daysLeft: Int get() {
    val end = budgetSpan.end.toDate()
    return max(1, Period.month.let { java.time.temporal.ChronoUnit.DAYS.between(LocalDate.now(), end).toInt() })
}

/** Ожидаемая доля бюджета к сегодняшнему дню. */
val AppData.expectedShare: Double get() {
    val s = budgetSpan
    return ((System.currentTimeMillis() - s.start).toDouble() / s.duration).coerceIn(0.0, 1.0)
}

/** Сколько можно тратить в день до конца месяца. */
val AppData.perDay: Double? get() {
    val b = settings.monthlyBudget ?: return null
    val before = spentThisMonth - spentToday
    return max(0.0, (b - before) / daysLeft)
}

enum class Pace { calm, ahead, over }

val AppData.pace: Pace get() {
    val b = settings.monthlyBudget ?: return Pace.calm
    val p = spentThisMonth / b
    return when {
        p > 1 -> Pace.over
        p > expectedShare + 0.05 -> Pace.ahead
        else -> Pace.calm
    }
}

data class CatShare(val category: SpendCategory, val amount: Double, val share: Double, val count: Int)

fun AppData.byCategory(span: Span, kind: TxKind = TxKind.expense): List<CatShare> {
    val list = items(span, kind)
    val total = list.sumOf { base(it) }.takeIf { it > 0 } ?: return emptyList()
    return list.groupBy { topCategory(it.categoryID)?.id ?: "other" }.mapNotNull { (id, ts) ->
        val c = category(id) ?: return@mapNotNull null
        val sum = ts.sumOf { base(it) }
        CatShare(c, sum, sum / total, ts.size)
    }.sortedByDescending { it.amount }
}

data class MerchantShare(val name: String, val amount: Double, val count: Int)

fun AppData.byMerchant(span: Span): List<MerchantShare> =
    items(span).filter { it.merchant.isNotBlank() }.groupBy { it.merchant }
        .map { (m, ts) -> MerchantShare(m, ts.sumOf { base(it) }, ts.size) }
        .sortedByDescending { it.amount }

/** Накопительная сумма трат по дням месяца — для графика «этот месяц против прошлого». */
fun AppData.cumulative(span: Span): List<Double> {
    val start = span.start.toDate()
    val days = java.time.temporal.ChronoUnit.DAYS.between(start, span.end.toDate()).toInt()
    val perDay = DoubleArray(days)
    for (t in items(span)) {
        val i = java.time.temporal.ChronoUnit.DAYS.between(start, t.date.toDate()).toInt()
        if (i in 0 until days) perDay[i] += base(t)
    }
    var acc = 0.0
    return perDay.map { acc += it; acc }
}

fun AppData.limitSpent(categoryID: String, span: Span): Double =
    items(span).filter { it.categoryID == categoryID || category(it.categoryID)?.parentID == categoryID }.sumOf { base(it) }

/** Ближайшие платежи по подпискам. */
fun AppData.upcoming(days: Int = 30): List<RecurringPayment> {
    val until = System.currentTimeMillis() + days * 86_400_000L
    return recurring.filter { it.active && it.nextDate <= until }.sortedBy { it.nextDate }
}

val AppData.monthlySubscriptions: Double get() = recurring.filter { it.active }.sumOf { convert(it.amount, it.currency) / it.months }

/** Чистые долги по людям: плюс — мне должны. */
fun AppData.debtNets(): List<Pair<String, Double>> =
    debts.filter { !it.settled }.groupBy { it.person.trim().lowercase() }.map { (_, ds) ->
        ds.first().person to ds.sumOf { (if (it.iOwe) -1 else 1) * convert(it.amount, it.currency) }
    }.filter { abs(it.second) > 0.004 }.sortedByDescending { abs(it.second) }

/** Группы операций по дням, новые сверху. */
data class DayGroup(val day: LocalDate, val txns: List<Txn>, val total: Double)

fun AppData.dayGroups(list: List<Txn>): List<DayGroup> =
    list.sortedByDescending { it.date }.groupBy { it.date.toDate() }.map { (d, ts) ->
        DayGroup(d, ts, ts.sumOf { when (it.kind) { TxKind.expense -> -base(it); TxKind.income -> base(it); else -> 0.0 } })
    }

/** Оценка финансов 0–10: соотношение трат и доходов, бюджет, подушка. */
fun AppData.score(): Int {
    val span = budgetSpan
    val inc = earned(span); val sp = spent(span)
    var s = 5.0
    if (inc > 0) s += ((inc - sp) / inc * 6).coerceIn(-3.0, 3.0)
    if (pace == Pace.calm && settings.monthlyBudget != null) s += 1
    if (pace == Pace.over) s -= 2
    val monthsCovered = if (sp > 0) netWorth / sp else 0.0
    if (monthsCovered >= 3) s += 1
    return s.roundToInt().coerceIn(0, 10)
}

// MARK: - Разбор сумм и калькулятор

object AmountParser {
    private val number = Regex("""-?\d[\d\s.,]*""")

    fun parse(text: String): Double? {
        val m = number.find(text) ?: return null
        var s = m.value.replace(" ", "").replace("\u00A0", "").trimEnd('.', ',').removePrefix("-")
        val lastDot = s.lastIndexOf('.'); val lastComma = s.lastIndexOf(',')
        s = when {
            lastDot >= 0 && lastComma >= 0 -> if (lastComma > lastDot) s.replace(".", "").replace(',', '.') else s.replace(",", "")
            lastComma >= 0 -> if (s.length - lastComma - 1 == 3 && s.count { it == ',' } >= 1 && s.length > 4) s.replace(",", "") else s.replace(',', '.')
            lastDot >= 0 -> if (s.length - lastDot - 1 == 3 && s.count { it == '.' } > 1) s.replace(".", "") else s
            else -> s
        }
        return s.toDoubleOrNull()
    }

    private val currencies = listOf(
        "RON" to listOf("lei", "лей", "ron"), "EUR" to listOf("€", "eur", "евро"), "USD" to listOf("$", "usd", "доллар"),
        "UAH" to listOf("₴", "грн", "uah"), "KZT" to listOf("₸", "тенге", "kzt", "тг"), "GBP" to listOf("£", "gbp"), "RUB" to listOf("₽", "руб", "rub", "р."),
        "PLN" to listOf("zł", "zl", "pln"),
    )

    fun currency(text: String): String? {
        val t = text.lowercase()
        return currencies.firstOrNull { (_, keys) -> keys.any { t.contains(it) } }?.first
    }
}

/** Фраза вроде «кофе 4,50 и такси 12» → несколько трат. */
object PhraseParser {
    data class Item(val text: String, val amount: Double, val currency: String?)

    private val split = Regex("""\s+(?:и|and|y|et|și|si|та|і|мен)\s+|[,;]\s+(?=\D)""", RegexOption.IGNORE_CASE)

    fun parse(text: String): List<Item> = text.split(split).mapNotNull { part ->
        val amount = AmountParser.parse(part) ?: return@mapNotNull null
        val cur = AmountParser.currency(part)
        val words = part.replace(Regex("""-?\d[\d\s.,]*"""), " ")
            .split(" ").filter { w -> w.isNotBlank() && AmountParser.currency(w) == null }
            .joinToString(" ").trim()
        if (words.isEmpty() && amount == 0.0) null else Item(words, amount, cur)
    }
}

/** Ключевые слова → категория (короткий набор, как в iOS). */
object Keywords {
    private val map = listOf(
        "cafe.coffee" to listOf("кофе", "coffee", "starbucks", "латте", "капучино", "cafea", "café", "кава"),
        "transport.taxi" to listOf("такси", "taxi", "uber", "bolt", "yandex"),
        "food.super" to listOf("lidl", "kaufland", "carrefour", "mega image", "auchan", "продукты", "супермаркет", "groceries", "pingo doce", "continente"),
        "cafe" to listOf("обед", "ужин", "ресторан", "lunch", "dinner", "restaurant", "pizza", "пицца", "бургер"),
        "cafe.delivery" to listOf("glovo", "wolt", "доставка", "delivery", "tazz"),
        "transport.fuel" to listOf("бензин", "заправка", "fuel", "petrom", "omv", "mol"),
        "transport.public" to listOf("метро", "автобус", "metro", "bus", "проезд"),
        "bills.subs" to listOf("netflix", "spotify", "youtube", "icloud", "подписка", "subscription"),
        "health.pharmacy" to listOf("аптека", "pharmacy", "farmacie", "лекарств"),
        "pets" to listOf("корм", "ветеринар", "zooplus", "fressnapf", "pet", "зоомагазин"),
        "shopping.clothes" to listOf("одежда", "zara", "h&m", "кроссовки"),
        "home.rent" to listOf("аренда", "rent", "chirie"),
        "in.salary" to listOf("зарплата", "salary", "salariu"),
    )

    fun category(text: String): String? {
        val t = text.lowercase()
        return map.firstOrNull { (_, words) -> words.any { t.contains(it) } }?.first
    }
}

object Calc {
    /** Простой калькулятор: + − × ÷ слева направо с приоритетом × ÷. */
    fun evaluate(expr: String): Double? {
        val tokens = Regex("""\d+(?:[.,]\d+)?|[+\-−×÷*/]""").findAll(expr).map { it.value.replace(',', '.') }.toList()
        if (tokens.isEmpty()) return null
        val nums = ArrayDeque<Double>(); val ops = ArrayDeque<Char>()
        fun prec(c: Char) = if (c == '×' || c == '÷' || c == '*' || c == '/') 2 else 1
        fun reduce() {
            val b = nums.removeLast(); val a = nums.removeLast()
            nums.addLast(when (ops.removeLast()) { '+' -> a + b; '-', '−' -> a - b; '×', '*' -> a * b; else -> if (b == 0.0) 0.0 else a / b })
        }
        for (t in tokens) {
            val n = t.toDoubleOrNull()
            if (n != null) { nums.addLast(n); continue }
            val op = t[0]
            while (ops.isNotEmpty() && nums.size >= 2 && prec(ops.last()) >= prec(op)) reduce()
            ops.addLast(op)
        }
        while (ops.isNotEmpty() && nums.size >= 2) reduce()
        return nums.lastOrNull()
    }
}

/** Кто кому сколько перевести, чтобы общие траты разделились поровну. */
object FairShare {
    data class Move(val from: String, val to: String, val amount: Double)

    fun settle(balances: List<Pair<String, Double>>): List<Move> {
        val debt = balances.filter { it.second < -0.5 }.map { it.first to -it.second }.sortedByDescending { it.second }.toMutableList()
        val cred = balances.filter { it.second > 0.5 }.sortedByDescending { it.second }.toMutableList()
        val out = mutableListOf<Move>()
        var i = 0; var j = 0
        while (i < debt.size && j < cred.size) {
            val x = minOf(debt[i].second, cred[j].second)
            out += Move(debt[i].first, cred[j].first, x)
            debt[i] = debt[i].first to debt[i].second - x
            cred[j] = cred[j].first to cred[j].second - x
            if (debt[i].second < 0.5) i++
            if (cred[j].second < 0.5) j++
        }
        return out
    }
}
