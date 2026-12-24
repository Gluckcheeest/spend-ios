package com.gluckcheeest.spend.ui.screens

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle

@Composable
fun dayLabel(day: LocalDate): String {
    val today = LocalDate.now()
    return when (day) {
        today -> stringResource(R.string.today)
        today.minusDays(1) -> stringResource(R.string.yesterday)
        else -> day.format(DateTimeFormatter.ofPattern("EEEE, d MMMM")).replaceFirstChar { it.titlecase() }
    }
}

@Composable
fun TransactionsScreen(store: SpendStore, open: (String) -> Unit, onBack: (() -> Unit)?) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var month by remember { mutableStateOf(LocalDate.now()) }
    var query by remember { mutableStateOf("") }
    var kindFilter by remember { mutableStateOf<TxKind?>(null) }
    val span = monthSpan(month)
    val list = d.txns.filter { it.date in span && (kindFilter == null || it.kind == kindFilter) }.filter { t ->
        query.isBlank() || listOf(t.merchant, t.note, d.category(t.categoryID)?.name ?: "", t.tags.joinToString(" ")).any { it.contains(query, true) } ||
            (AmountParser.parse(query)?.let { kotlin.math.abs(it - t.amount) < 0.01 } ?: false)
    }
    val groups = d.dayGroups(list)
    val base = d.settings.baseCurrency

    LazyColumn(Modifier.fillMaxSize().backdrop(Palette.blue), contentPadding = PaddingValues(bottom = 120.dp)) {
        item { PageTop(stringResource(R.string.transactions), onBack) }
        item {
            Column(Modifier.padding(horizontal = DS.s16)) {
                OutlinedTextField(query, { query = it }, Modifier.fillMaxWidth(), singleLine = true, shape = CircleShape,
                    leadingIcon = { Icon(Icons.Rounded.Search, null) }, placeholder = { Text(stringResource(R.string.search_txns)) },
                    colors = OutlinedTextFieldDefaults.colors(unfocusedContainerColor = c.card, focusedContainerColor = c.card, unfocusedBorderColor = Color.Transparent, focusedBorderColor = c.line))
                Spacer(Modifier.height(DS.s12))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(Period.month.label(month), style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                        Text(stringResource(R.string.spent_received, Money.format(d.spent(span), base), Money.format(d.earned(span), base)),
                            style = MaterialTheme.typography.bodySmall, color = c.secondary)
                    }
                    PeriodPill("", { month = month.minusMonths(1) }, if (month.withDayOfMonth(1) < LocalDate.now().withDayOfMonth(1)) ({ month = month.plusMonths(1) }) else null)
                }
                Spacer(Modifier.height(DS.s10))
                Row(horizontalArrangement = Arrangement.spacedBy(DS.s8)) {
                    Chip(stringResource(R.string.all), kindFilter == null) { kindFilter = null }
                    Chip(stringResource(R.string.expenses), kindFilter == TxKind.expense) { kindFilter = TxKind.expense }
                    Chip(stringResource(R.string.incomes), kindFilter == TxKind.income) { kindFilter = TxKind.income }
                    Chip(stringResource(R.string.transfers), kindFilter == TxKind.transfer) { kindFilter = TxKind.transfer }
                }
            }
        }
        if (groups.isEmpty()) item {
            EmptyState(Icons.Rounded.SearchOff, stringResource(R.string.nothing_found), stringResource(R.string.nothing_found_sub), Palette.blue)
        }
        groups.forEach { g ->
            item(key = "h" + g.day) {
                Row(Modifier.fillMaxWidth().padding(start = DS.s16, end = DS.s16, top = DS.s20, bottom = DS.s4), verticalAlignment = Alignment.CenterVertically) {
                    Text(dayLabel(g.day), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f).semantics { heading() })
                    Text((if (g.total > 0) "+" else "") + Money.format(g.total, base), color = if (g.total > 0) Palette.income else c.secondary, style = MaterialTheme.typography.bodyMedium.merge(NumberStyle))
                }
            }
            items(g.txns, key = { it.id }) { t ->
                Box(Modifier.padding(horizontal = DS.s16)) { TxnRow(t, d) { open("txn/${t.id}") } }
            }
        }
    }
}
