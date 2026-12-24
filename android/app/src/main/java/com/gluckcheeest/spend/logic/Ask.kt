package com.gluckcheeest.spend.logic

import com.gluckcheeest.spend.data.*
import java.text.Normalizer
import java.time.DayOfWeek
import java.time.LocalDate
import kotlin.math.abs

/** «Спросить Spend»: вопрос обычными словами на 7 языках → точный расчёт по операциям. Без интернета. */
data class AskQuery(
    val metric: Metric = Metric.total,
    val scope: Scope = Scope.expense,
    val range: Range = Range.thisMonth,
    val rangeGiven: Boolean = false,
    val days: Days = Days.any,
    val categoryID: String? = null,
    val merchant: String? = null,
    val topByMerchant: Boolean = false,
) {
    enum class Metric { total, count, average, perDay, perMonth, biggest, top, compare, share }
    enum class Scope { expense, income, net }
    enum class Range { today, yesterday, thisWeek, lastWeek, thisMonth, lastMonth, last7, last30, last90, thisYear, lastYear, all }
    enum class Days { any, weekends, weekdays }
}

data class AskAnswer(
    val query: AskQuery,
    val amount: Double,
    /** Для «сколько раз» и подписи. */
    val count: Int,
    /** Для сравнения: прошлый период. */
    val previous: Double? = null,
    val rows: List<Pair<String, Double>> = emptyList(),
    val biggest: Txn? = null,
    val txns: List<Txn> = emptyList(),
)

object AskEngine {
    fun normalize(s: String): String {
        val l = s.lowercase().replace('ё', 'е')
        return Normalizer.normalize(l, Normalizer.Form.NFD).replace(Regex("\\p{M}+"), "")
    }

    private fun has(q: String, words: List<String>) = words.any { q.contains(normalize(it)) }

    fun parse(text: String, d: AppData): AskQuery {
        val q = " " + normalize(text) + " "
        var r = AskQuery()
        val ranges = listOf(
            AskQuery.Range.yesterday to listOf("вчера", "yesterday", "ayer", "hier", "ieri", "вчора", "кеше"),
            AskQuery.Range.today to listOf("сегодня", "today", "hoy", "aujourd", "astazi", "azi ", "сьогодні", "бугин", "бүгін"),
            AskQuery.Range.lastWeek to listOf("прошлой неделе", "прошлую неделю", "last week", "semana pasada", "semaine derniere", "saptamana trecuta", "минулого тижня", "өткен апта"),
            AskQuery.Range.thisWeek to listOf("этой неделе", "эту неделю", "this week", "esta semana", "cette semaine", "saptamana aceasta", "цього тижня", "осы апта"),
            AskQuery.Range.lastMonth to listOf("прошлом месяце", "прошлый месяц", "last month", "mes pasado", "mois dernier", "luna trecuta", "минулого місяця", "өткен ай"),
            AskQuery.Range.lastYear to listOf("прошлом году", "прошлый год", "last year", "ano pasado", "annee derniere", "anul trecut", "минулого року", "өткен жыл"),
            AskQuery.Range.thisYear to listOf("этом году", "этот год", "за год", "this year", "este ano", "cette annee", "anul acesta", "цього року", "за рік", "осы жыл", "биыл"),
            AskQuery.Range.last7 to listOf("7 дней", "7 days", "7 dias", "7 jours", "7 zile", "7 днів", "7 күн"),
            AskQuery.Range.last30 to listOf("30 дней", "30 days", "30 dias", "30 jours", "30 zile", "30 днів", "30 күн"),
            AskQuery.Range.last90 to listOf("3 месяц", "квартал", "3 months", "quarter", "3 meses", "trimestre", "3 mois", "3 luni", "3 місяц", "3 ай"),
            AskQuery.Range.all to listOf("за все время", "все время", "all time", "ever", "siempre", "depuis le debut", "dintotdeauna", "весь час", "барлық уақыт"),
            AskQuery.Range.thisMonth to listOf("этом месяце", "этот месяц", "за месяц", "this month", "este mes", "ce mois", "luna aceasta", "luna asta", "цього місяця", "осы ай"),
        )
        ranges.firstOrNull { has(q, it.second) }?.let { r = r.copy(range = it.first, rangeGiven = true) }
        if (has(q, listOf("выходн", "weekend", "fin de semana", "week-end", "sfarsit de saptamana", "вихідн", "демалыс"))) r = r.copy(days = AskQuery.Days.weekends)
        else if (has(q, listOf("будн", "weekday", "entre semana", "en semaine", "zile lucratoare", "будні", "жұмыс күн"))) r = r.copy(days = AskQuery.Days.weekdays)
        if (has(q, listOf("заработ", "доход", "получил", "зарплат", "earn", "income", "made", "ingres", "gane", "revenu", "gagne", "venit", "castig", "дохід", "заробив", "табыс"))) r = r.copy(scope = AskQuery.Scope.income)
        if (has(q, listOf("сэконом", "накопил", "отложил", "осталось", "save", "saved", "left over", "ahorr", "econom", "заощад", "залишилось", "үнем"))) r = r.copy(scope = AskQuery.Scope.net)
        val metric = when {
            has(q, listOf("сколько раз", "как часто", "how many times", "how often", "cuantas veces", "combien de fois", "de cate ori", "скільки разів", "неше рет")) -> AskQuery.Metric.count
            has(q, listOf("в среднем", "средн", "average", "en promedio", "de media", "en moyenne", "in medie", "у середньому", "середн", "орташа")) ->
                if (has(q, listOf("в день", "per day", "a day", "al dia", "par jour", "pe zi", "на день", "күніне"))) AskQuery.Metric.perDay
                else if (has(q, listOf("в месяц", "per month", "a month", "al mes", "par mois", "pe luna", "на місяць", "айына"))) AskQuery.Metric.perMonth
                else AskQuery.Metric.average
            has(q, listOf("в день", "per day", "a day", "al dia", "par jour", "pe zi", "на день", "күніне")) -> AskQuery.Metric.perDay
            has(q, listOf("самая большая", "самую большую", "крупнейш", "самая дорогая", "biggest", "largest", "most expensive", "mas grande", "plus grosse", "cea mai mare", "найбільш", "ең үлкен")) -> AskQuery.Metric.biggest
            has(q, listOf("больше всего", "куда уходит", "на что трачу", "на что уходит", "топ", "most", "top ", "where does", "where do", "en que gasto", "ou va", "pe ce cheltui", "найбільше", "на що", "неге жұмса")) -> AskQuery.Metric.top
            has(q, listOf("сравни", "по сравнению", "чем в прошлом", "compare", "compared", "vs", "than last", "compara", "par rapport", "fata de", "порівн", "салыстыр")) -> AskQuery.Metric.compare
            has(q, listOf("какая доля", "процент", "доля", "what share", "what percent", "porcentaje", "pourcentage", "procent", "частка", "відсот", "үлес")) -> AskQuery.Metric.share
            else -> AskQuery.Metric.total
        }
        r = r.copy(metric = metric)
        if (metric == AskQuery.Metric.top && has(q, listOf("магазин", "где ", "shop", "store", "merchant", "tienda", "magasin", "magazin", "дүкен"))) r = r.copy(topByMerchant = true)
        val merchants = d.txns.map { it.merchant }.filter { it.length >= 3 }.toSet()
        merchants.filter { q.contains(normalize(it)) }.maxByOrNull { it.length }?.let { r = r.copy(merchant = it) }
        if (r.merchant == null || metric == AskQuery.Metric.top) r = r.copy(categoryID = category(q, d, r.scope))
        if (metric == AskQuery.Metric.compare) r = r.copy(rangeGiven = true)
        return r
    }

    private fun stem(w: String) = when { w.length >= 6 -> w.dropLast(2); w.length == 5 -> w.dropLast(1); else -> w }
    private val stop = setOf("сколько", "трачу", "потратил", "тратил", "уходит", "этом", "месяце", "неделе", "году", "прошлом", "how", "much", "spend", "spent",
        "did", "this", "last", "month", "week", "year", "cuanto", "gasto", "combien", "depense", "cheltui", "скільки", "қанша", "average", "среднем", "выходным")

    private fun category(q: String, d: AppData, scope: AskQuery.Scope): String? {
        val kind = if (scope == AskQuery.Scope.income) TxKind.income else TxKind.expense
        val words = q.split(Regex("[^\\p{L}]+")).filter { it.length >= 3 && it !in stop }
        var best: Pair<SpendCategory, Int>? = null
        for (c in d.categories.filter { it.kind == kind }) {
            val name = normalize(c.name)
            val parts = name.split(Regex("[^\\p{L}]+")).filter { it.length >= 4 || name.length <= 4 }.filter { it.isNotBlank() }
            if (parts.isEmpty()) continue
            val hits = parts.count { p -> words.any { it.startsWith(stem(p)) || stem(it) == stem(p) } }
            if (hits == 0) continue
            val score = hits * 100 + (if (hits == parts.size) 50 else 0) + (if (c.parentID == null) 0 else 5)
            if (score > (best?.second ?: 0)) best = c to score
        }
        best?.let { return it.first.id }
        for (w in words.filter { it.length >= 4 }) Keywords.category(w)?.let { id -> if (d.category(id) != null) return id }
        return null
    }

    fun span(r: AskQuery.Range, today: LocalDate = LocalDate.now()): Span {
        fun back(n: Long) = Span(today.minusDays(n - 1).startMillis(), today.plusDays(1).startMillis())
        return when (r) {
            AskQuery.Range.today -> back(1)
            AskQuery.Range.yesterday -> Span(today.minusDays(1).startMillis(), today.startMillis())
            AskQuery.Range.thisWeek -> Period.week.span(today)
            AskQuery.Range.lastWeek -> Period.week.span(today.minusWeeks(1))
            AskQuery.Range.thisMonth -> Period.month.span(today)
            AskQuery.Range.lastMonth -> Period.month.span(today.minusMonths(1))
            AskQuery.Range.last7 -> back(7)
            AskQuery.Range.last30 -> back(30)
            AskQuery.Range.last90 -> back(90)
            AskQuery.Range.thisYear -> Period.year.span(today)
            AskQuery.Range.lastYear -> Period.year.span(today.minusYears(1))
            AskQuery.Range.all -> Span(0, today.plusDays(1).startMillis())
        }
    }

    private fun previous(r: AskQuery.Range, today: LocalDate = LocalDate.now()): Span = when (r) {
        AskQuery.Range.thisMonth -> Period.month.span(today.minusMonths(1))
        AskQuery.Range.lastMonth -> Period.month.span(today.minusMonths(2))
        AskQuery.Range.thisWeek -> Period.week.span(today.minusWeeks(1))
        AskQuery.Range.lastWeek -> Period.week.span(today.minusWeeks(2))
        AskQuery.Range.thisYear -> Period.year.span(today.minusYears(1))
        else -> { val s = span(r, today); Span(s.start - s.duration, s.start) }
    }

    private fun list(d: AppData, q: AskQuery, s: Span, kind: TxKind): List<Txn> = d.items(s, kind).filter { t ->
        val dow = t.date.toDate().dayOfWeek
        val weekend = dow == DayOfWeek.SATURDAY || dow == DayOfWeek.SUNDAY
        (q.days == AskQuery.Days.any || (q.days == AskQuery.Days.weekends) == weekend) &&
            (q.categoryID == null || t.categoryID == q.categoryID || d.category(t.categoryID)?.parentID == q.categoryID) &&
            (q.merchant == null || t.merchant.equals(q.merchant, true))
    }

    fun answer(q: AskQuery, d: AppData): AskAnswer {
        val s = span(q.range)
        val kind = if (q.scope == AskQuery.Scope.income) TxKind.income else TxKind.expense
        val ts = list(d, q, s, kind)
        var sum = ts.sumOf { d.base(it) }
        if (q.scope == AskQuery.Scope.net) sum = list(d, q.copy(categoryID = null, merchant = null), s, TxKind.income).sumOf { d.base(it) } - sum
        val days = ((minOf(s.end, System.currentTimeMillis()) - maxOf(s.start, ts.minOfOrNull { it.date } ?: s.start)) / 86_400_000.0).coerceAtLeast(1.0)
        return when (q.metric) {
            AskQuery.Metric.count -> AskAnswer(q, sum, ts.size, txns = ts)
            AskQuery.Metric.average -> AskAnswer(q, if (ts.isEmpty()) 0.0 else sum / ts.size, ts.size, txns = ts)
            AskQuery.Metric.perDay -> AskAnswer(q, sum / days, ts.size, txns = ts)
            AskQuery.Metric.perMonth -> AskAnswer(q, sum / (days / 30.4).coerceAtLeast(1.0), ts.size, txns = ts)
            AskQuery.Metric.biggest -> { val b = ts.maxByOrNull { d.base(it) }; AskAnswer(q, b?.let { d.base(it) } ?: 0.0, ts.size, biggest = b, txns = listOfNotNull(b)) }
            AskQuery.Metric.top -> {
                val rows = if (q.topByMerchant) ts.filter { it.merchant.isNotBlank() }.groupBy { it.merchant }.map { it.key to it.value.sumOf { t -> d.base(t) } }
                else ts.groupBy { d.topCategory(it.categoryID)?.name ?: "—" }.map { it.key to it.value.sumOf { t -> d.base(t) } }
                AskAnswer(q, sum, ts.size, rows = rows.sortedByDescending { it.second }.take(5), txns = ts)
            }
            AskQuery.Metric.compare -> {
                val prev = list(d, q, previous(q.range), kind).sumOf { d.base(it) }
                AskAnswer(q, sum, ts.size, previous = prev, txns = ts)
            }
            AskQuery.Metric.share -> {
                val all = d.items(s, kind).sumOf { d.base(it) }
                AskAnswer(q, if (all > 0) sum / all * 100 else 0.0, ts.size, txns = ts)
            }
            AskQuery.Metric.total -> AskAnswer(q, sum, ts.size, txns = ts)
        }
    }

    /** Подсказки-вопросы: из реальных данных пользователя. */
    fun suggestions(d: AppData, template: (String) -> String): List<String> {
        val top = d.byCategory(d.budgetSpan).firstOrNull()?.category?.name
        val shop = d.byMerchant(d.budgetSpan).firstOrNull()?.name
        return listOfNotNull(top?.let { template("cat:$it") }, shop?.let { template("shop:$it") })
    }

    fun change(a: AskAnswer): Int? = a.previous?.takeIf { it > 0 }?.let { ((a.amount - it) / it * 100).toInt() }
    fun isEmpty(a: AskAnswer) = abs(a.amount) < 0.005 && a.count == 0
}
