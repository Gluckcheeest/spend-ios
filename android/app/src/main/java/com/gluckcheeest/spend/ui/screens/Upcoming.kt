package com.gluckcheeest.spend.ui.screens

import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*
import kotlinx.coroutines.launch
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.format.TextStyle
import java.time.temporal.TemporalAdjusters
import java.util.Locale

/** Списание платежа в конкретный день. */
data class Charge(val r: RecurringPayment, val day: LocalDate)

/** Все списания до даты: подписка раз в месяц за 30 дней даст одно, раз в неделю — четыре. */
fun AppData.charges(until: LocalDate): List<Charge> = recurring.filter { it.active }.flatMap { r ->
    val out = mutableListOf<Charge>()
    var d = r.nextDate.toDate()
    val step = r.months.coerceAtLeast(1).toLong()
    var n = 0
    while (!d.isAfter(until) && n < 60) { if (!d.isBefore(LocalDate.now())) out += Charge(r, d); d = d.plusMonths(step); n++ }
    out
}.sortedBy { it.day }

/** Следующая зарплата: месяц после последней записанной. */
fun AppData.nextPayday(): LocalDate? = txns.filter { it.kind == TxKind.income && it.categoryID == "in.salary" }.maxByOrNull { it.date }
    ?.date?.toDate()?.plusMonths(1)?.takeIf { it.isAfter(LocalDate.now()) }

/** Значок платежа: кружок его цвета с первой буквой. */
@Composable
fun PayIcon(r: RecurringPayment, size: Dp) {
    Box(Modifier.size(size).clip(CircleShape).background(Palette.hex(r.colorHex)), contentAlignment = Alignment.Center) {
        Text(r.name.take(1).uppercase(), color = Color.White, fontWeight = FontWeight.Black, fontSize = (size.value * 0.45f).sp)
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun UpcomingScreen(store: SpendStore, onBack: () -> Unit, open: (String) -> Unit, startExpanded: Boolean = false) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val today = LocalDate.now()
    val payday = d.nextPayday()
    var range by remember { mutableIntStateOf(0) }
    var expanded by remember { mutableStateOf(startExpanded) }
    var selected by remember { mutableStateOf<LocalDate?>(null) }
    var menu by remember { mutableStateOf<Charge?>(null) }
    val end = when (range) { 0 -> today.plusDays(7); 2 -> payday ?: today.plusDays(30); else -> today.plusDays(30) }
    val list = d.charges(end)
    val byDay = list.groupBy { it.day }
    val total = list.sumOf { d.convert(it.r.amount, it.r.currency) }
    val base = d.settings.baseCurrency
    val balance = d.netWorth
    val short = run { var left = balance; byDay.keys.sorted().firstOrNull { day -> left -= byDay[day]!!.sumOf { d.convert(it.r.amount, it.r.currency) }; left < 0 } }
    val state = rememberLazyListState()
    val scope = rememberCoroutineScope()
    val days = byDay.keys.sorted()
    val paidMsg = stringResource(R.string.recorded)
    val skippedMsg = stringResource(R.string.up_skipped)

    Column(Modifier.fillMaxSize().backdrop(Palette.indigo)) {
        PageTop(stringResource(R.string.up_title), onBack)
        LazyColumn(state = state, contentPadding = PaddingValues(start = DS.s16, end = DS.s16, bottom = DS.s32), verticalArrangement = Arrangement.spacedBy(DS.s12)) {
            item {
                SpendCard(tint = Palette.indigo) {
                    Text(stringResource(R.string.up_will_charge).uppercase(), color = Palette.indigo, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold)
                    BigAmount(total, base, 42.sp)
                    Text(pluralStringResource(R.plurals.payments_n, list.size, list.size) + " · ${today.startMillis().shortDay()} – ${end.startMillis().shortDay()}", color = c.secondary)
                    Spacer(Modifier.height(6.dp))
                    if (short != null) Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.Warning, null, tint = Palette.coral, modifier = Modifier.size(18.dp)); Spacer(Modifier.width(6.dp))
                        Text(stringResource(R.string.up_short, short.startMillis().shortDay()), color = Palette.coral, fontWeight = FontWeight.SemiBold)
                    } else if (d.accounts.isNotEmpty()) Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.CheckCircle, null, tint = Palette.income, modifier = Modifier.size(18.dp)); Spacer(Modifier.width(6.dp))
                        Text(stringResource(R.string.up_after, Money.format(balance - total, base)), color = Palette.income, fontWeight = FontWeight.SemiBold)
                    }
                }
            }
            item {
                Segments(range, buildList { add(0 to stringResource(R.string.up_7)); add(1 to stringResource(R.string.up_30)); if (payday != null) add(2 to stringResource(R.string.up_payday)) }, { range = it })
            }
            item {
                SpendCard(Modifier.animateContentSize(), padding = DS.s12) {
                    val arrow by animateFloatAsState(if (expanded) 180f else 0f, label = "arrow")
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(Period.month.label(today), Modifier.weight(1f), fontWeight = FontWeight.Bold)
                        Box(Modifier.size(34.dp).clip(CircleShape).background(c.raised).clickable { expanded = !expanded }, contentAlignment = Alignment.Center) {
                            Icon(Icons.Rounded.ExpandMore, stringResource(if (expanded) R.string.up_week else R.string.up_month), modifier = Modifier.rotate(arrow))
                        }
                    }
                    Spacer(Modifier.height(DS.s8))
                    val start = if (expanded) today.withDayOfMonth(1).with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)) else today
                    val count = if (expanded) 42 else 7
                    Row { (0 until 7).forEach { i -> Text(start.plusDays(i.toLong()).dayOfWeek.getDisplayName(TextStyle.NARROW_STANDALONE, Locale.getDefault()), Modifier.weight(1f), textAlign = TextAlign.Center, color = c.secondary, style = MaterialTheme.typography.labelSmall) } }
                    (0 until count / 7).forEach { w ->
                        Row {
                            (0..6).forEach { i ->
                                val day = start.plusDays((w * 7 + i).toLong())
                                val items = byDay[day].orEmpty()
                                val dim = day.isBefore(today) || day.isAfter(end) || (expanded && day.month != today.month)
                                Column(Modifier.weight(1f).height(56.dp).alpha(if (dim) 0.4f else 1f).clip(androidx.compose.foundation.shape.RoundedCornerShape(12.dp))
                                    .clickable(enabled = items.isNotEmpty()) {
                                        selected = day
                                        val idx = days.indexOf(day)
                                        if (idx >= 0) scope.launch { state.animateScrollToItem(3 + idx) }
                                    }, horizontalAlignment = Alignment.CenterHorizontally) {
                                    val on = selected == day
                                    Box(Modifier.size(28.dp).clip(CircleShape).background(if (on) c.control else if (day == today) c.raised else Color.Transparent), contentAlignment = Alignment.Center) {
                                        Text("${day.dayOfMonth}", color = if (on) c.onControl else if (day == today) c.ink else c.secondary, fontWeight = if (day == today) FontWeight.Black else FontWeight.SemiBold, fontSize = 13.sp)
                                    }
                                    Spacer(Modifier.height(3.dp))
                                    Box(Modifier.height(16.dp), contentAlignment = Alignment.Center) {
                                        items.take(3).forEachIndexed { k, ch -> Box(Modifier.offset(x = (k * 7 - (minOf(items.size, 3) - 1) * 3.5).dp)) { PayIcon(ch.r, 16.dp) } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            if (list.isEmpty()) item { SpendCard { EmptyState(Icons.Rounded.CheckCircle, stringResource(R.string.up_none), stringResource(R.string.up_none_sub), Palette.income) } }
            days.forEach { day ->
                item(key = day.toString()) {
                    val items = byDay[day].orEmpty()
                    val isShort = day == short
                    SpendCard(padding = DS.s14) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(when (day) { today -> stringResource(R.string.today); today.plusDays(1) -> stringResource(R.string.up_tomorrow); else -> day.startMillis().dateLabel() },
                                Modifier.weight(1f), color = if (isShort) Palette.coral else c.secondary, fontWeight = FontWeight.SemiBold)
                            Text("−" + Money.format(items.sumOf { d.convert(it.r.amount, it.r.currency) }, base), color = c.secondary, style = MaterialTheme.typography.bodySmall.merge(NumberStyle))
                        }
                        items.forEach { ch ->
                            val acc = d.account(ch.r.accountID) ?: d.defaultAccount
                            Box {
                                Row(Modifier.fillMaxWidth().combinedClickable(onClick = { open("subscriptions") }, onLongClick = { menu = ch }).padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                                    PayIcon(ch.r, 40.dp)
                                    Spacer(Modifier.width(DS.s12))
                                    Column(Modifier.weight(1f)) {
                                        Text(ch.r.name, fontWeight = FontWeight.SemiBold, maxLines = 1)
                                        Text(listOfNotNull(acc?.name, if (ch.r.months == 1) stringResource(R.string.up_monthly) else pluralStringResource(R.plurals.up_every_months, ch.r.months, ch.r.months)).joinToString(" · "),
                                            color = c.secondary, style = MaterialTheme.typography.bodySmall, maxLines = 1)
                                    }
                                    Text((if (ch.r.variable) "≈ " else "") + Money.format(ch.r.amount, ch.r.currency), fontWeight = FontWeight.SemiBold, style = NumberStyle)
                                }
                                DropdownMenu(menu == ch, { menu = null }) {
                                    DropdownMenuItem({ Text(stringResource(R.string.up_pay_now)) }, {
                                        menu = null
                                        store.add(Txn(amount = ch.r.amount, currency = ch.r.currency, accountID = ch.r.accountID ?: d.defaultAccount?.id, categoryID = ch.r.categoryID, merchant = ch.r.name, source = "recurring"))
                                        store.change { dd -> dd.copy(recurring = dd.recurring.map { if (it.id == ch.r.id) it.copy(nextDate = it.nextDate.toDate().plusMonths(it.months.coerceAtLeast(1).toLong()).startMillis() + 9 * 3_600_000L) else it }) }
                                        store.show("$paidMsg: ${ch.r.name}")
                                    }, leadingIcon = { Icon(Icons.Rounded.CheckCircle, null) })
                                    DropdownMenuItem({ Text(stringResource(R.string.up_skip)) }, {
                                        menu = null
                                        store.change { dd -> dd.copy(recurring = dd.recurring.map { if (it.id == ch.r.id) it.copy(nextDate = it.nextDate.toDate().plusMonths(it.months.coerceAtLeast(1).toLong()).startMillis() + 9 * 3_600_000L) else it }) }
                                        store.show("$skippedMsg: ${ch.r.name}")
                                    }, leadingIcon = { Icon(Icons.Rounded.SkipNext, null) })
                                }
                            }
                        }
                    }
                }
            }
            item {
                SecondaryButton(stringResource(R.string.up_all), Modifier.fillMaxWidth()) { open("subscriptions") }
            }
        }
    }
}

private fun Long.shortDay(): String = toDate().format(java.time.format.DateTimeFormatter.ofPattern("d MMM", Locale.getDefault()))
