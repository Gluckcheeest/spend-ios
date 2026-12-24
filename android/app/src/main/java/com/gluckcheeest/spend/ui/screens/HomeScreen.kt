package com.gluckcheeest.spend.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*
import java.time.LocalTime
import kotlin.math.roundToInt

/** Живой фон главной: холодный свет (индиго + синий), ярче у верха; при перерасходе — коралл. */
@Composable
fun Modifier.homeAura(over: Boolean): Modifier {
    val c = LocalSpend.current
    val t1 = if (over) Palette.coral else Palette.indigo
    val t2 = if (over) Palette.amber else Palette.blue
    return this.background(c.bg).drawBehind {
        val h = size.height * 0.55f
        drawRect(Brush.radialGradient(listOf(t1.copy(alpha = if (c.dark) 0.55f else 0.34f), Color.Transparent),
            center = Offset(size.width * 0.3f, 0f), radius = size.width * 0.95f))
        drawRect(Brush.radialGradient(listOf(t2.copy(alpha = if (c.dark) 0.40f else 0.26f), Color.Transparent),
            center = Offset(size.width * 0.95f, h * 0.15f), radius = size.width * 0.8f))
    }
}

@Composable
fun HomeScreen(store: SpendStore, open: (String) -> Unit, add: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val base = d.settings.baseCurrency
    val hidden = d.settings.hideAmounts
    val greeting = when (LocalTime.now().hour) {
        in 5..11 -> R.string.greet_morning; in 12..17 -> R.string.greet_day; in 18..22 -> R.string.greet_evening; else -> R.string.greet_night
    }
    Column(
        Modifier.fillMaxSize().homeAura(d.pace == Pace.over).verticalScroll(rememberScrollState())
            .statusBarsPadding().padding(horizontal = DS.s16).padding(bottom = 120.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(top = DS.s12)) {
            Column(Modifier.weight(1f)) {
                Text(stringResource(greeting) + if (d.settings.userName.isNotBlank()) ", ${d.settings.userName}" else "",
                    style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                Text(stringResource(R.string.today), style = MaterialTheme.typography.bodyMedium, color = c.secondary)
            }
            RoundIcon(if (hidden) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility, stringResource(R.string.a11y_hide_amounts)) {
                store.settings { it.copy(hideAmounts = !it.hideAmounts) }
            }
            Spacer(Modifier.width(DS.s8))
            RoundIcon(Icons.Rounded.Settings, stringResource(R.string.settings)) { open("settings") }
        }

        Spacer(Modifier.height(DS.s20))
        Hero(d, hidden) { open("budgets") }
        Spacer(Modifier.height(DS.s16))

        Row(horizontalArrangement = Arrangement.spacedBy(DS.s12)) {
            MiniStat(Modifier.weight(1f), Icons.Rounded.WbSunny, stringResource(R.string.today), d.spentToday, base, Palette.amber, hidden)
            val perDay = d.perDay
            if (perDay != null) MiniStat(Modifier.weight(1f), Icons.Rounded.CalendarMonth, stringResource(R.string.per_day_can), perDay, base, Palette.indigo, hidden)
            else MiniStat(Modifier.weight(1f), Icons.Rounded.CalendarMonth, stringResource(R.string.this_month), d.spentThisMonth, base, Palette.indigo, hidden)
        }

        val next = d.upcoming(7).firstOrNull()
        if (next != null) {
            Spacer(Modifier.height(DS.s12))
            SpendCard(onClick = { open("subscriptions") }, padding = DS.s14) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.Autorenew, null, tint = Palette.indigo)
                    Spacer(Modifier.width(DS.s10))
                    val days = java.time.temporal.ChronoUnit.DAYS.between(java.time.LocalDate.now(), next.nextDate.toDate()).toInt().coerceAtLeast(0)
                    Text(pluralStringResource(R.plurals.charge_in_days, days, next.name, days) + " · " + Money.format(next.amount, next.currency),
                        style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                }
            }
        }

        Spacer(Modifier.height(DS.s20))
        Row(verticalAlignment = Alignment.CenterVertically) {
            SectionLabel(stringResource(R.string.accounts), Modifier.weight(1f))
            Text(if (hidden) "•••" else Money.format(d.netWorth, base, decimals = false), color = c.secondary, style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.clickable { open("accounts") })
        }
        LazyRow(horizontalArrangement = Arrangement.spacedBy(DS.s12)) {
            items(d.accounts.filter { !it.archived }) { a -> AccountTile(a, d.balance(a), hidden) { open("accounts") } }
        }

        Spacer(Modifier.height(DS.s20))
        SpendCard {
            CardHeader(Icons.Rounded.History, stringResource(R.string.recent), Palette.blue) {
                Text(stringResource(R.string.all), color = c.secondary, style = MaterialTheme.typography.labelLarge, modifier = Modifier.clickable { open("transactions") })
            }
            val recent = d.txns.sortedByDescending { it.date }.take(6)
            if (recent.isEmpty()) {
                EmptyState(Icons.Rounded.ReceiptLong, stringResource(R.string.empty_txns_title), stringResource(R.string.empty_txns_sub), Palette.blue,
                    stringResource(R.string.add_expense), add)
            } else recent.forEach { TxnRow(it, d) { open("txn/${it.id}") } }
        }
    }
}

@Composable
private fun Hero(d: AppData, hidden: Boolean, onClick: () -> Unit) {
    val c = LocalSpend.current
    val b = d.settings.monthlyBudget
    val spent = d.spentThisMonth
    val base = d.settings.baseCurrency
    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth().clickable(onClick = onClick)) {
        Box(Modifier.size(120.dp), contentAlignment = Alignment.Center) {
            val p = if (b != null && b > 0) spent / b else 0.0
            ProgressRing(p, Modifier.fillMaxSize(), 13.dp, tint = if (d.pace == Pace.over) Palette.coral else c.accent, tint2 = c.accent3)
            Text("${(p * 100).roundToInt()}%", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
        }
        Spacer(Modifier.width(DS.s16))
        Column {
            Text(stringResource(if (b != null) R.string.left else R.string.spent_this_month), color = c.secondary, style = MaterialTheme.typography.bodyMedium)
            BigAmount(if (b != null) b - spent else spent, base, 40.sp, hidden = hidden)
            if (b != null) Text(stringResource(R.string.of_amount, Money.format(b, base, decimals = false)), color = c.tertiary, style = MaterialTheme.typography.bodySmall)
        }
    }
}

@Composable
private fun MiniStat(modifier: Modifier, icon: androidx.compose.ui.graphics.vector.ImageVector, title: String, value: Double, currency: String, tint: Color, hidden: Boolean) {
    SpendCard(modifier, padding = DS.s14) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(icon, null, tint = tint, modifier = Modifier.size(16.dp)); Spacer(Modifier.width(6.dp))
            Text(title, style = MaterialTheme.typography.labelLarge, color = tint, fontWeight = FontWeight.SemiBold, maxLines = 1)
        }
        Spacer(Modifier.height(DS.s6))
        Text(if (hidden) "•••" else Money.format(value, currency), style = MaterialTheme.typography.titleLarge.merge(NumberStyle), fontWeight = FontWeight.Bold, maxLines = 1)
    }
}

@Composable
fun AccountTile(a: Account, balance: Double, hidden: Boolean, onClick: () -> Unit) {
    val color = Palette.hex(a.colorHex)
    Column(
        Modifier.width(200.dp).clip(RoundedCornerShape(22.dp))
            .background(Brush.linearGradient(listOf(color, color.copy(alpha = 0.65f))))
            .clickable(onClick = onClick).padding(DS.s16)
            .semantics(mergeDescendants = true) { contentDescription = "${a.name}: ${Money.format(balance, a.currency)}" },
    ) {
        Icon(icon(accountIcon(a.kind)), null, tint = Color.White)
        Spacer(Modifier.height(DS.s16))
        Text(a.name, color = Color.White.copy(alpha = 0.85f), style = MaterialTheme.typography.labelLarge)
        Text(if (hidden) "•••" else Money.format(balance, a.currency), color = Color.White, style = MaterialTheme.typography.titleLarge.merge(NumberStyle), fontWeight = FontWeight.Bold, maxLines = 1)
    }
}

@Composable
fun RoundIcon(icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, onClick: () -> Unit) {
    val c = LocalSpend.current
    Box(Modifier.size(44.dp).clip(CircleShape).background(c.card.copy(alpha = if (c.dark) 0.6f else 0.85f)).clickable(onClick = onClick), contentAlignment = Alignment.Center) {
        Icon(icon, label, tint = c.ink)
    }
}
