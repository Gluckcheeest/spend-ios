package com.gluckcheeest.spend.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*
import kotlin.math.roundToInt

@Composable
fun BudgetsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val base = d.settings.baseCurrency
    val green = Palette.income
    var editing by remember { mutableStateOf(false) }
    var limitFor by remember { mutableStateOf<SpendCategory?>(null) }
    val b = d.settings.monthlyBudget

    Column(Modifier.fillMaxSize().backdrop(green).verticalScroll(rememberScrollState()).padding(bottom = 60.dp)) {
        PageTop(stringResource(R.string.budgets), onBack)
        Column(Modifier.padding(horizontal = DS.s16), verticalArrangement = Arrangement.spacedBy(DS.s12)) {
            if (b == null) {
                SpendCard { EmptyState(Icons.Rounded.PieChart, stringResource(R.string.no_budget_title), stringResource(R.string.no_budget_sub), green, stringResource(R.string.set_budget)) { editing = true } }
            } else {
                val spent = d.spentThisMonth
                val p = spent / b
                val pace = d.pace
                val tint = when (pace) { Pace.over -> Palette.coral; Pace.ahead -> Palette.amber; Pace.calm -> green }
                SpendCard(tint = tint) {
                    CardHeader(Icons.Rounded.PieChart, stringResource(R.string.month_budget), tint) {
                        StatusPill(stringResource(when (pace) { Pace.over -> R.string.pace_over; Pace.ahead -> R.string.pace_ahead; Pace.calm -> R.string.pace_calm }), tint)
                    }
                    Box(Modifier.fillMaxWidth().padding(vertical = DS.s8), contentAlignment = Alignment.Center) {
                        ProgressRing(p, Modifier.size(220.dp), 20.dp, tint, if (pace == Pace.calm) Palette.cyan else null, marker = d.expectedShare)
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(stringResource(R.string.left), color = c.secondary)
                            Text(Money.format(b - spent, base), fontSize = 30.sp, fontWeight = FontWeight.Bold, style = NumberStyle)
                            Text(stringResource(R.string.of_amount, Money.format(b, base)), color = c.tertiary, style = MaterialTheme.typography.bodySmall)
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(DS.s8)) {
                        Tile(Modifier.weight(1f), Money.format(d.perDay ?: 0.0, base), stringResource(R.string.per_day_can), tint)
                        Tile(Modifier.weight(1f), "${d.daysLeft}", stringResource(R.string.days_left), c.ink)
                        Tile(Modifier.weight(1f), "${(p * 100).roundToInt()}%", stringResource(R.string.spent), tint)
                    }
                    Spacer(Modifier.height(DS.s10))
                    Text(stringResource(R.string.pace_hint), color = c.secondary, style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
                    Spacer(Modifier.height(DS.s10))
                    SecondaryButton(stringResource(R.string.change_budget), Modifier.fillMaxWidth()) { editing = true }
                }
            }

            SectionLabel(stringResource(R.string.category_limits))
            val tops = d.categories.filter { it.kind == TxKind.expense && it.parentID == null && !it.hidden }.sortedBy { it.order }
            SpendCard {
                tops.forEach { cat ->
                    val limit = d.settings.categoryLimits[cat.id]
                    val used = d.limitSpent(cat.id, d.budgetSpan)
                    if (limit == null && used == 0.0) return@forEach
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(vertical = DS.s6)) {
                        CategoryIcon(cat, 36.dp)
                        Spacer(Modifier.width(DS.s12))
                        Column(Modifier.weight(1f)) {
                            Row {
                                Text(cat.name, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                                Text(if (limit != null) "${Money.format(used, base, false)} / ${Money.format(limit, base, false)}" else Money.format(used, base, false),
                                    style = MaterialTheme.typography.bodyMedium.merge(NumberStyle), color = if (limit != null && used > limit) Palette.coral else c.secondary)
                            }
                            Spacer(Modifier.height(5.dp))
                            if (limit != null) Bar(used / limit, if (used > limit) Palette.coral else Palette.hex(cat.colorHex))
                            else TextButton(onClick = { limitFor = cat }, contentPadding = PaddingValues(0.dp)) { Text(stringResource(R.string.set_limit), style = MaterialTheme.typography.labelMedium) }
                        }
                        if (limit != null) IconButton(onClick = { limitFor = cat }) { Icon(Icons.Rounded.Edit, stringResource(R.string.change_limit), tint = c.tertiary) }
                    }
                }
            }
        }
    }

    if (editing) AmountDialog(stringResource(R.string.month_budget), b) { v ->
        editing = false
        if (v != null) store.settings { it.copy(monthlyBudget = v.takeIf { it > 0 }) }
    }
    limitFor?.let { cat ->
        AmountDialog(cat.name, d.settings.categoryLimits[cat.id]) { v ->
            limitFor = null
            if (v != null) store.settings { s -> s.copy(categoryLimits = if (v > 0) s.categoryLimits + (cat.id to v) else s.categoryLimits - cat.id) }
        }
    }
}

@Composable
private fun Tile(modifier: Modifier, value: String, title: String, tint: androidx.compose.ui.graphics.Color) {
    val c = LocalSpend.current
    Column(modifier.background(c.raised, RoundedCornerShape(16.dp)).padding(DS.s10), horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, color = tint, fontWeight = FontWeight.Bold, style = NumberStyle, maxLines = 1)
        Text(title, color = c.secondary, style = MaterialTheme.typography.labelSmall, maxLines = 1)
    }
}

/** Ввод суммы в диалоге. null — отмена, 0 — убрать. */
@Composable
fun AmountDialog(title: String, initial: Double?, onResult: (Double?) -> Unit) {
    var text by remember { mutableStateOf(initial?.let { if (it % 1.0 == 0.0) it.toLong().toString() else it.toString() } ?: "") }
    AlertDialog(
        onDismissRequest = { onResult(null) },
        title = { Text(title) },
        text = {
            OutlinedTextField(text, { text = it }, singleLine = true, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                placeholder = { Text("0") })
        },
        confirmButton = { TextButton(onClick = { onResult(AmountParser.parse(text) ?: 0.0) }) { Text(stringResource(R.string.save)) } },
        dismissButton = { TextButton(onClick = { onResult(null) }) { Text(stringResource(R.string.cancel)) } },
    )
}
