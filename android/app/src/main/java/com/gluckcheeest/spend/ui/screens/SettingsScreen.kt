package com.gluckcheeest.spend.ui.screens

import android.content.Intent
import androidx.appcompat.app.AppCompatDelegate
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.os.LocaleListCompat
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*

private val currencies = listOf("EUR", "USD", "RON", "UAH", "KZT", "GBP", "PLN", "CHF", "TRY", "RUB")
private val languages = listOf("" to R.string.lang_system, "ru" to R.string.lang_ru, "en" to R.string.lang_en, "es" to R.string.lang_es,
    "fr" to R.string.lang_fr, "kk" to R.string.lang_kk, "uk" to R.string.lang_uk, "ro" to R.string.lang_ro)

@Composable
fun SettingsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val ctx = LocalContext.current
    var pick by remember { mutableStateOf<String?>(null) }
    var budget by remember { mutableStateOf(false) }
    val currentLang = AppCompatDelegate.getApplicationLocales().toLanguageTags().substringBefore('-')

    Column(Modifier.fillMaxSize().backdrop(Palette.indigo).verticalScroll(rememberScrollState()).padding(bottom = 60.dp)) {
        PageTop(stringResource(R.string.settings), onBack)
        Column(Modifier.padding(horizontal = DS.s16), verticalArrangement = Arrangement.spacedBy(DS.s12)) {
            SpendCard(tint = Palette.indigo) {
                Text(d.settings.userName.ifBlank { stringResource(R.string.profile) }, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                Text(stringResource(R.string.profile_stats, d.txns.size, d.accounts.size), color = c.secondary)
            }
            SectionLabel(stringResource(R.string.main))
            SpendCard(padding = 0.dp) {
                SettingRow(Icons.Rounded.Euro, Palette.orange, stringResource(R.string.base_currency), d.settings.baseCurrency) { pick = "currency" }
                SettingRow(Icons.Rounded.PieChart, Palette.income, stringResource(R.string.month_budget), d.settings.monthlyBudget?.let { Money.format(it, d.settings.baseCurrency) } ?: stringResource(R.string.not_set)) { budget = true }
                SettingRow(Icons.Rounded.DarkMode, Palette.indigo, stringResource(R.string.theme), stringResource(listOf(R.string.theme_system, R.string.theme_dark, R.string.theme_light)[d.settings.theme])) { pick = "theme" }
                SettingRow(Icons.Rounded.Language, Palette.blue, stringResource(R.string.language), stringResource(languages.firstOrNull { it.first == currentLang }?.second ?: R.string.lang_system)) { pick = "language" }
            }
            SectionLabel(stringResource(R.string.data))
            SpendCard(padding = 0.dp) {
                SettingRow(Icons.Rounded.IosShare, Palette.sky, stringResource(R.string.export_csv), null) {
                    val send = Intent(Intent.ACTION_SEND).apply { type = "text/csv"; putExtra(Intent.EXTRA_TEXT, Csv.export(store.value)) }
                    ctx.startActivity(Intent.createChooser(send, ctx.getString(R.string.export_csv)))
                }
                SettingRow(Icons.Rounded.AutoAwesome, Palette.violet, stringResource(R.string.see_example), null) {
                    store.change { Demo.data(ctx) }
                }
            }
            Text(stringResource(R.string.privacy_note), color = c.tertiary, style = MaterialTheme.typography.bodySmall)
        }
    }

    when (pick) {
        "currency" -> Picker(stringResource(R.string.base_currency), currencies.map { it to it }, d.settings.baseCurrency) { v -> pick = null; v?.let { cur -> store.settings { it.copy(baseCurrency = cur) } } }
        "theme" -> Picker(stringResource(R.string.theme), listOf(0 to stringResource(R.string.theme_system), 1 to stringResource(R.string.theme_dark), 2 to stringResource(R.string.theme_light)), d.settings.theme) { v ->
            pick = null; v?.let { t -> store.settings { it.copy(theme = t) } }
        }
        "language" -> Picker(stringResource(R.string.language), languages.map { it.first to stringResource(it.second) }, currentLang) { v ->
            pick = null
            v?.let { AppCompatDelegate.setApplicationLocales(if (it.isEmpty()) LocaleListCompat.getEmptyLocaleList() else LocaleListCompat.forLanguageTags(it)) }
        }
    }
    if (budget) AmountDialog(stringResource(R.string.month_budget), d.settings.monthlyBudget) { v ->
        budget = false
        if (v != null) store.settings { it.copy(monthlyBudget = v.takeIf { it > 0 }) }
    }
}

@Composable
private fun <T> Picker(title: String, items: List<Pair<T, String>>, selected: T, onResult: (T?) -> Unit) {
    AlertDialog(
        onDismissRequest = { onResult(null) },
        title = { Text(title) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                items.forEach { (v, label) ->
                    Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                        RadioButton(v == selected, { onResult(v) })
                        Text(label)
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = { onResult(null) }) { Text(stringResource(R.string.cancel)) } },
    )
}

/** CSV в том же виде, что у iOS-версии: дата;тип;сумма;валюта;категория;счёт;магазин;заметка. */
object Csv {
    fun export(d: AppData): String {
        val sb = StringBuilder("date;kind;amount;currency;category;account;merchant;note\n")
        d.txns.sortedBy { it.date }.forEach { t ->
            fun q(s: String) = if (s.contains(';') || s.contains('"') || s.contains('\n')) "\"" + s.replace("\"", "\"\"") + "\"" else s
            sb.append(listOf(t.date.toDate().toString(), t.kind.name, "%.2f".format(java.util.Locale.ROOT, t.amount), t.currency, t.categoryID ?: "",
                d.account(t.accountID)?.name ?: "", t.merchant, t.note).joinToString(";") { q(it) }).append('\n')
        }
        return sb.toString()
    }

    private fun cells(line: String, sep: Char): List<String> {
        val out = mutableListOf<String>(); val cur = StringBuilder(); var quoted = false; var i = 0
        while (i < line.length) {
            val ch = line[i]
            when {
                ch == '"' && quoted && line.getOrNull(i + 1) == '"' -> { cur.append('"'); i++ }
                ch == '"' -> quoted = !quoted
                ch == sep && !quoted -> { out += cur.toString(); cur.clear() }
                else -> cur.append(ch)
            }
            i++
        }
        out += cur.toString()
        return out.map { it.trim() }
    }

    /** Импорт своего CSV или выписки банка: ищем колонки даты, суммы, валюты, описания по заголовку; разделитель ; , или таб. */
    fun import(text: String, d: AppData): List<Txn> {
        val lines = text.lines().filter { it.isNotBlank() }
        if (lines.size < 2) return emptyList()
        val sep = listOf(';', '\t', ',').maxByOrNull { s -> lines.first().count { it == s } } ?: ';'
        val head = cells(lines.first(), sep).map { it.lowercase() }
        fun col(vararg names: String) = head.indexOfFirst { h -> names.any { h.contains(it) } }
        val iDate = col("date", "дата", "data", "fecha"); val iAmount = col("amount", "сумма", "suma", "importe", "montant", "sum")
        val iCur = col("currency", "валют", "moneda", "devise", "valuta"); val iCat = col("category", "категор")
        val iShop = col("merchant", "магазин", "description", "описан", "descriere", "payee", "beneficiar")
        val iNote = col("note", "замет", "comment"); val iKind = col("kind", "тип", "type")
        if (iAmount < 0) return emptyList()
        val known = d.txns.map { Triple(it.date.toDate(), it.amount, it.merchant) }.toSet()
        return lines.drop(1).mapNotNull { l ->
            val c = cells(l, sep)
            val raw = c.getOrNull(iAmount) ?: return@mapNotNull null
            val v = AmountParser.parse(raw.replace("−", "-")) ?: return@mapNotNull null
            val negative = raw.trim().startsWith("-") || raw.trim().startsWith("−")
            val date = c.getOrNull(iDate)?.let { s ->
                runCatching { java.time.LocalDate.parse(s.take(10)) }.getOrNull()
                    ?: Regex("""(\d{1,2})[./](\d{1,2})[./](\d{2,4})""").find(s)?.let { m -> runCatching { java.time.LocalDate.of(m.groupValues[3].toInt().let { y -> if (y < 100) 2000 + y else y }, m.groupValues[2].toInt(), m.groupValues[1].toInt()) }.getOrNull() }
            } ?: java.time.LocalDate.now()
            val shop = c.getOrNull(iShop).orEmpty()
            val kind = c.getOrNull(iKind)?.let { k -> TxKind.entries.firstOrNull { it.name == k } } ?: if (iKind < 0 && !negative && head.none { it.contains("kind") } && raw.trim().startsWith("+")) TxKind.income else TxKind.expense
            val cat = c.getOrNull(iCat)?.takeIf { id -> d.categories.any { it.id == id } } ?: if (kind == TxKind.income) "in.other" else Keywords.category(shop) ?: "other"
            if (Triple(date, kotlin.math.abs(v), shop) in known) return@mapNotNull null
            Txn(kind = kind, amount = kotlin.math.abs(v), currency = c.getOrNull(iCur)?.uppercase()?.takeIf { it.length == 3 } ?: d.settings.baseCurrency,
                accountID = d.defaultAccount?.id, categoryID = cat, merchant = shop, note = c.getOrNull(iNote).orEmpty(), date = date.startMillis() + 12 * 3_600_000L, source = "csv")
        }
    }
}
