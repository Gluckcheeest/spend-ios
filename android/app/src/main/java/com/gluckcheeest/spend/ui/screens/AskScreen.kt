package com.gluckcheeest.spend.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*
import kotlin.math.abs
import kotlin.math.roundToInt

/** «Спросить Spend»: вопросы обычными словами, ответ считается по операциям на телефоне. */
@Composable
fun AskScreen(store: SpendStore, onBack: () -> Unit, initial: List<String> = emptyList()) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var text by remember { mutableStateOf("") }
    var history by remember { mutableStateOf(initial.map { it to AskEngine.answer(AskEngine.parse(it, d), d) }) }
    val list = rememberLazyListState()
    val base = d.settings.baseCurrency
    val examples = listOf(stringResource(R.string.ask_ex1), stringResource(R.string.ask_ex2), stringResource(R.string.ask_ex3),
        stringResource(R.string.ask_ex4), stringResource(R.string.ask_ex5), stringResource(R.string.ask_ex6))
    fun ask(q: String) {
        if (q.isBlank()) return
        history = history + (q to AskEngine.answer(AskEngine.parse(q, d), d))
        text = ""
    }
    LaunchedEffect(history.size) { if (history.isNotEmpty()) list.animateScrollToItem(history.size + 1) }

    Column(Modifier.fillMaxSize().backdrop(Palette.violet).imePadding()) {
        PageTop(stringResource(R.string.ask_spend), onBack)
        LazyColumn(Modifier.weight(1f), state = list, contentPadding = PaddingValues(DS.s16), verticalArrangement = Arrangement.spacedBy(DS.s12)) {
            item {
                if (history.isEmpty()) Column(Modifier.fillMaxWidth().padding(vertical = DS.s24), horizontalAlignment = Alignment.CenterHorizontally) {
                    Icon(Icons.Rounded.AutoAwesome, null, tint = Palette.violet, modifier = Modifier.size(44.dp))
                    Spacer(Modifier.height(DS.s12))
                    Text(stringResource(R.string.ask_title), style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                    Spacer(Modifier.height(DS.s6))
                    Text(stringResource(R.string.ask_sub), color = c.secondary, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                }
            }
            items(history) { (q, a) ->
                Column(verticalArrangement = Arrangement.spacedBy(DS.s8)) {
                    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterEnd) {
                        Text(q, color = c.onControl, modifier = Modifier.clip(RoundedCornerShape(18.dp)).background(c.control).padding(horizontal = 14.dp, vertical = 10.dp))
                    }
                    AnswerCard(a, d, base)
                }
            }
            item {
                Text(stringResource(R.string.examples).uppercase(), style = MaterialTheme.typography.labelSmall, color = Palette.violet, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(DS.s8))
                examples.forEach { e ->
                    Text(e, modifier = Modifier.padding(bottom = DS.s8).clip(CircleShape).background(c.card).clickable { ask(e) }.padding(horizontal = 14.dp, vertical = 10.dp))
                }
            }
        }
        Row(Modifier.fillMaxWidth().navigationBarsPadding().padding(DS.s12), verticalAlignment = Alignment.CenterVertically) {
            OutlinedTextField(text, { text = it }, Modifier.weight(1f), singleLine = true, shape = CircleShape, placeholder = { Text(stringResource(R.string.ask_placeholder)) },
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Send), keyboardActions = KeyboardActions(onSend = { ask(text) }),
                colors = OutlinedTextFieldDefaults.colors(unfocusedContainerColor = c.card, focusedContainerColor = c.card, unfocusedBorderColor = Color.Transparent, focusedBorderColor = c.line))
            Spacer(Modifier.width(DS.s8))
            Box(Modifier.size(50.dp).clip(CircleShape).background(if (text.isBlank()) c.raised else c.control).clickable { ask(text) }, contentAlignment = Alignment.Center) {
                Icon(Icons.AutoMirrored.Rounded.Send, stringResource(R.string.ask_send), tint = if (text.isBlank()) c.tertiary else c.onControl)
            }
        }
    }
}

@Composable
private fun AnswerCard(a: AskAnswer, d: AppData, base: String) {
    val c = LocalSpend.current
    val q = a.query
    val subject = q.merchant ?: q.categoryID?.let { d.category(it)?.name }
    val range = stringResource(rangeTitle(q.range))
    SpendCard(tint = Palette.violet) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Rounded.AutoAwesome, null, tint = Palette.violet, modifier = Modifier.size(16.dp))
            Spacer(Modifier.width(6.dp))
            Text(listOfNotNull(subject, range, when (q.days) { AskQuery.Days.weekends -> stringResource(R.string.weekends); AskQuery.Days.weekdays -> stringResource(R.string.weekdays); else -> null }).joinToString(" · "),
                style = MaterialTheme.typography.labelMedium, color = Palette.violet, fontWeight = FontWeight.SemiBold)
        }
        Spacer(Modifier.height(DS.s8))
        when (q.metric) {
            AskQuery.Metric.count -> Text(pluralStringResourceSafe(a.count), fontSize = 30.sp, fontWeight = FontWeight.Bold)
            AskQuery.Metric.share -> Text("${a.amount.roundToInt()}%", fontSize = 34.sp, fontWeight = FontWeight.Bold)
            else -> BigAmount(a.amount, base, 34.sp, color = if (q.scope == AskQuery.Scope.income) Palette.income else c.ink)
        }
        val caption = when (q.metric) {
            AskQuery.Metric.total -> stringResource(if (q.scope == AskQuery.Scope.income) R.string.ask_earned else if (q.scope == AskQuery.Scope.net) R.string.ask_net else R.string.ask_spent_n, a.count)
            AskQuery.Metric.average -> stringResource(R.string.ask_avg)
            AskQuery.Metric.perDay -> stringResource(R.string.ask_per_day)
            AskQuery.Metric.perMonth -> stringResource(R.string.ask_per_month)
            AskQuery.Metric.compare -> AskEngine.change(a)?.let { stringResource(if (it > 0) R.string.ask_more else R.string.ask_less, abs(it), Money.format(a.previous ?: 0.0, base)) } ?: stringResource(R.string.ask_no_prev)
            AskQuery.Metric.biggest -> a.biggest?.let { "${it.title.ifBlank { d.category(it.categoryID)?.name ?: "" }} · ${it.date.dateLabel()}" } ?: stringResource(R.string.ask_nothing)
            AskQuery.Metric.share -> stringResource(R.string.ask_share)
            else -> ""
        }
        if (caption.isNotBlank()) Text(caption, color = c.secondary, style = MaterialTheme.typography.bodyMedium)
        if (a.rows.isNotEmpty()) {
            Spacer(Modifier.height(DS.s8))
            val max = a.rows.maxOf { it.second }.coerceAtLeast(1.0)
            a.rows.forEach { (name, v) ->
                Row(Modifier.padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(name, modifier = Modifier.width(120.dp), maxLines = 1, style = MaterialTheme.typography.bodyMedium)
                    Bar(v / max, Palette.violet, Modifier.weight(1f))
                    Spacer(Modifier.width(DS.s8))
                    Text(Money.format(v, base, false), style = MaterialTheme.typography.bodyMedium.merge(NumberStyle), fontWeight = FontWeight.SemiBold)
                }
            }
        }
        if (AskEngine.isEmpty(a)) Text(stringResource(R.string.ask_nothing), color = c.tertiary, style = MaterialTheme.typography.bodySmall)
    }
}

@Composable
private fun pluralStringResourceSafe(n: Int) = androidx.compose.ui.res.pluralStringResource(R.plurals.times, n, n)

fun rangeTitle(r: AskQuery.Range) = when (r) {
    AskQuery.Range.today -> R.string.today; AskQuery.Range.yesterday -> R.string.yesterday
    AskQuery.Range.thisWeek -> R.string.this_week; AskQuery.Range.lastWeek -> R.string.last_week
    AskQuery.Range.thisMonth -> R.string.this_month; AskQuery.Range.lastMonth -> R.string.last_month
    AskQuery.Range.last7 -> R.string.last_7; AskQuery.Range.last30 -> R.string.last_30; AskQuery.Range.last90 -> R.string.last_90
    AskQuery.Range.thisYear -> R.string.this_year; AskQuery.Range.lastYear -> R.string.last_year; AskQuery.Range.all -> R.string.all_time
}
