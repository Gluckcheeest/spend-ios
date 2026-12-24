package com.gluckcheeest.spend.logic

import com.gluckcheeest.spend.data.*
import java.time.LocalDate
import kotlin.math.abs

/** Снимок банка или страница выписки → много операций. Тот же разбор, что в iOS (StatementParser). */
object StatementParser {
    data class Row(val merchant: String, val amount: Double, val currency: String?, val date: LocalDate?, val income: Boolean, val hint: String = "")

    val today = listOf("сегодня", "today", "hoy", "aujourd'hui", "aujourd’hui", "бүгін", "сьогодні", "azi", "astăzi", "astazi", "dzisiaj", "heute", "oggi")
    val yesterday = listOf("вчера", "yesterday", "ayer", "hier", "кеше", "вчора", "ieri", "wczoraj", "gestern")
    private val skip = listOf("итого", "всего", "баланс", "остаток", "balance", "total", "available", "доступно", "disponibil", "sold ", "saldo", "solde",
        "лимит", "limit", "кэшбэк", "cashback", "spent in", "потрачено за", "income", "доходы", "расходы", "expenses")
    private val incomeWords = listOf("зачисл", "поступ", "пополн", "перевод от", "возврат", "refund", "salary", "зарплат", "incasare", "încasare", "primit",
        "ingreso", "reembolso", "remboursement", "virement reçu", "түсті", "зарахув", "надійш", "повернен")
    private val months = mapOf(
        "янв" to 1, "фев" to 2, "мар" to 3, "апр" to 4, "мая" to 5, "май" to 5, "июн" to 6, "июл" to 7, "авг" to 8, "сен" to 9, "окт" to 10, "ноя" to 11, "дек" to 12,
        "jan" to 1, "feb" to 2, "mar" to 3, "apr" to 4, "may" to 5, "jun" to 6, "jul" to 7, "aug" to 8, "sep" to 9, "oct" to 10, "nov" to 11, "dec" to 12,
        "ene" to 1, "abr" to 4, "ago" to 8, "dic" to 12, "janv" to 1, "févr" to 2, "mars" to 3, "avr" to 4, "mai" to 5, "juin" to 6, "juil" to 7, "août" to 8, "sept" to 9, "déc" to 12,
        "ian" to 1, "iun" to 6, "iul" to 7, "noi" to 11, "січ" to 1, "лют" to 2, "бер" to 3, "кві" to 4, "тра" to 5, "чер" to 6, "лип" to 7, "сер" to 8, "вер" to 9, "жов" to 10, "лис" to 11, "гру" to 12,
        "қаң" to 1, "ақп" to 2, "нау" to 3, "сәу" to 4, "мам" to 5, "мау" to 6, "шіл" to 7, "там" to 8, "қыр" to 9, "қаз" to 10, "қар" to 11, "жел" to 12,
    )
    private val amountRe = Regex("""([+\-−–]?)\s?((?:\d{1,3}(?:[  .,]\d{3})+|\d+)(?:[.,]\d{1,2})?)\s?(zł|zl|lei|ron|€|eur|\$|usd|£|gbp|₽|руб|р\.|₴|грн|₸|тг|kzt|uah|pln|rub)?(?![\d%])""", RegexOption.IGNORE_CASE)

    data class Found(val value: Double, val sign: Int, val currency: String?, val start: Int)

    fun amount(line: String): Found? {
        val clean = line.replace(Regex("""\d{1,2}[./-]\d{1,2}[./-]\d{2,4}|\d{1,2}:\d{2}""")) { " ".repeat(it.value.length) }
        for (m in amountRe.findAll(clean).toList().reversed()) {
            val sign = m.groupValues[1]; val num = m.groupValues[2]; val cur = m.groupValues[3].ifEmpty { null }
            val cents = Regex("""[.,]\d{2}$""").containsMatchIn(num)
            if (!cents && cur == null && sign.isEmpty()) continue
            val v = AmountParser.parse(num.replace(" ", "").replace(" ", "")) ?: continue
            if (v <= 0 || v >= 10_000_000) continue
            return Found(v, if (sign.isEmpty()) 0 else if (sign == "+") 1 else -1, cur?.let { AmountParser.currency(it) }, m.range.first)
        }
        return null
    }

    fun date(line: String, now: LocalDate = LocalDate.now()): LocalDate? {
        val l = line.lowercase().trim()
        if (today.any { l.startsWith(it) }) return now
        if (yesterday.any { l.startsWith(it) }) return now.minusDays(1)
        Regex("""(\d{1,2})[./](\d{1,2})(?:[./](\d{2,4}))?""").find(l)?.let { m ->
            val d = m.groupValues[1].toInt(); val mo = m.groupValues[2].toInt()
            if (d in 1..31 && mo in 1..12) {
                var y = m.groupValues[3].toIntOrNull() ?: now.year
                if (y < 100) y += 2000
                return runCatching { LocalDate.of(y, mo, d) }.getOrNull()
            }
        }
        val words = l.split(Regex("""[^\p{L}\p{N}]+""")).filter { it.isNotEmpty() }
        if (words.size > 5) return null
        var day: Int? = null; var month: Int? = null; var year: Int? = null
        for (w in words) {
            val n = w.toIntOrNull()
            if (n != null) { if (n > 1900) year = n else if (n in 1..31 && day == null) day = n }
            else if (month == null) months.keys.filter { w.startsWith(it) }.maxByOrNull { it.length }?.let { month = months[it] }
        }
        val d = day ?: return null; val mo = month ?: return null
        var y = year ?: now.year
        val cand = runCatching { LocalDate.of(y, mo, d) }.getOrNull() ?: return null
        if (year == null && cand.isAfter(now.plusDays(1))) y -= 1
        return runCatching { LocalDate.of(y, mo, d) }.getOrNull()
    }

    private fun isText(s: String) = s.count { it.isLetter() } >= 3

    private fun otherWords(s: String) = s.lowercase().split(Regex("""[^\p{L}\p{N}]+""")).filter { it.isNotEmpty() }
        .count { w -> w.toIntOrNull() == null && months.keys.none { w.startsWith(it) && w.length <= it.length + 6 } }

    /** Подписи под операцией: банк, карта, категория. Название операции ими не бывает. */
    private val subtitleWords = listOf("bank", "банк", "card", "карта", "картка", "visa", "mastercard", "maestro", "··", "**", "•••",
        "restaurant", "groceries", "transport", "taxi", "shopping", "entertainment", "health", "travel", "subscriptions", "utilities",
        "продукты", "такси", "кафе", "рестораны", "транспорт", "покупки", "развлечения", "здоровье", "подписки", "коммуналка", "одежда",
        "supermercado", "restaurantes", "courses", "restaurants", "transports", "cumpărături", "restaurante", "продукти", "ресторани", "азық-түлік")

    fun isSubtitle(line: String, categories: List<String>): Boolean {
        val l = line.lowercase()
        return subtitleWords.any { l.contains(it) } || categories.any { c -> c.isNotEmpty() && (l == c || l.startsWith("$c ") || l.endsWith(" $c")) }
    }

    fun parse(lines: List<String>, now: LocalDate = LocalDate.now(), categories: List<String> = emptyList()): List<Row> {
        val cats = categories.map { it.lowercase() }
        val rows = mutableListOf<Row>()
        var day: LocalDate? = null
        var pending = mutableListOf<String>()
        fun attach(extra: List<String>) {
            if (extra.isEmpty() || rows.isEmpty()) return
            val last = rows.last(); val add = extra.joinToString(" · ")
            rows[rows.lastIndex] = last.copy(hint = (if (last.hint.isEmpty()) add else last.hint + " · " + add).take(80))
        }
        for (raw in lines) {
            val line = raw.trim()
            if (line.isEmpty()) continue
            val low = line.lowercase()
            val a = amount(line)
            val dd = date(line, now)
            if (dd != null) {
                val rest = a?.let { line.substring(0, it.start) } ?: line
                if (today.any { low.startsWith(it) } || yesterday.any { low.startsWith(it) } || otherWords(rest) <= 1) {
                    attach(pending); day = dd; pending = mutableListOf(); continue
                }
            }
            if (skip.any { low.contains(it) }) { pending = mutableListOf(); continue }
            if (a == null) { if (isText(line)) pending.add(line); continue }
            val before = line.substring(0, a.start).trim(' ', '·', '•', '-', '–', '—', ':')
            var name = before; var hint = ""
            if (!isText(before)) {
                // Название — в строках выше. Подписи до названия — прошлой операции, после — этой.
                val names = pending.indices.filter { !isSubtitle(pending[it], cats) }
                val ni = if (rows.isEmpty()) names.firstOrNull() else names.lastOrNull()
                if (ni != null) { attach(pending.subList(0, ni)); name = pending[ni]; hint = pending.drop(ni + 1).joinToString(" · ") }
                else { name = pending.firstOrNull() ?: ""; hint = pending.drop(1).joinToString(" · ") }
            } else if (rows.isNotEmpty()) attach(pending)
            pending = mutableListOf()
            if (!isText(name)) continue
            val incomeWord = incomeWords.any { (name + " " + low).lowercase().contains(it) }
            rows += Row(clean(name), a.value, a.currency, day, a.sign > 0 || (a.sign == 0 && incomeWord), hint)
        }
        attach(pending)
        return rows
    }

    fun clean(s: String): String = s.replace(Regex("""\s{2,}"""), " ").trim(' ', '·', '•', '-', '–', '—', ':', '*')
        .replace(Regex("""\s*(\.\.\.|…)$"""), "").take(60)

    private val totalWords = listOf("итого", "итог", "к оплате", "всего", "сумма", "total", "amount due", "to pay", "total de plata", "suma", "summe", "montant", "importe", "razem")

    fun looksLikeStatement(lines: List<String>, rows: List<Row>): Boolean {
        // «Total spent in October» в банке — не итог чека.
        val spent = listOf("spent", "потрачено", "витрачено", "cheltuit", "gastado", "dépensé", "жұмсалды", "расходы за")
        val low = lines.map { it.lowercase() }.filter { l -> spent.none { l.contains(it) } }.joinToString("\n")
        val receipt = totalWords.any { low.contains(it) } || low.contains("cif") || low.contains("инн") || low.contains("bon fiscal")
        if (rows.size >= 2) return !receipt || rows.size >= 4
        return rows.size == 1 && !receipt && rows[0].date != null
    }
}

/** Найденная операция на экране результатов. */
data class ScanRow(
    val id: String = java.util.UUID.randomUUID().toString(),
    val merchant: String, val amount: Double, val currency: String, val date: LocalDate?, val income: Boolean,
    val categoryID: String?, val on: Boolean, val duplicate: Boolean, val hint: String = "", val discount: Double? = null,
)

object ScanRows {
    fun isDuplicate(d: AppData, amount: Double, date: LocalDate?, kind: TxKind): Boolean =
        date != null && d.txns.any { it.kind == kind && abs(it.amount - amount) < 0.01 && it.date.toDate() == date }

    fun category(d: AppData, text: String, income: Boolean): String? =
        d.rules.firstOrNull { !it.ignore && text.contains(it.contains, true) }?.categoryID ?: if (income) "in.other" else Keywords.category(text)

    fun make(rows: List<StatementParser.Row>, d: AppData): List<ScanRow> = rows.map { r ->
        val kind = if (r.income) TxKind.income else TxKind.expense
        val dup = isDuplicate(d, r.amount, r.date, kind)
        ScanRow(merchant = r.merchant, amount = r.amount, currency = r.currency ?: d.settings.baseCurrency, date = r.date, income = r.income,
            categoryID = category(d, r.merchant + " " + r.hint, r.income), on = !dup, duplicate = dup, hint = r.hint)
    }

    fun make(r: ReceiptParser.Result, d: AppData): ScanRow? {
        val total = r.total ?: return null
        val date = r.date?.toDate()
        val dup = isDuplicate(d, total, date, TxKind.expense)
        return ScanRow(merchant = r.merchant ?: "", amount = total, currency = d.settings.baseCurrency, date = date, income = false,
            categoryID = r.merchant?.let { category(d, it, false) } ?: "food.super", on = !dup, duplicate = dup, discount = r.discount)
    }
}
