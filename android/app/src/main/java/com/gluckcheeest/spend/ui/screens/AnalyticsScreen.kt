package com.gluckcheeest.spend.ui.screens

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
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
import java.time.LocalDate
import kotlin.math.roundToInt

@Composable
fun AnalyticsScreen(store: SpendStore, open: (String) -> Unit, onBack: (() -> Unit)?) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var period by remember { mutableStateOf(Period.month) }
    var day by remember { mutableStateOf(LocalDate.now()) }
    val span = period.span(day)
    val prev = period.span(period.shift(day, -1))
    val base = d.settings.baseCurrency
    val spent = d.spent(span); val earned = d.earned(span); val prevSpent = d.spent(prev)
    val violet = Palette.violet

    Column(Modifier.fillMaxSize().backdrop(violet).verticalScroll(rememberScrollState()).padding(bottom = 120.dp)) {
        PageTop(stringResource(R.string.analytics), onBack)
        Column(Modifier.padding(horizontal = DS.s16), verticalArrangement = Arrangement.spacedBy(DS.s12)) {
            Segments(period, listOf(Period.week to stringResource(R.string.week), Period.month to stringResource(R.string.month), Period.year to stringResource(R.string.year)), { period = it })
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                PeriodPill(period.label(day), { day = period.shift(day, -1) },
                    if (period.span(period.shift(day, 1)).start <= System.currentTimeMillis()) ({ day = period.shift(day, 1) }) else null)
            }

            // Этот период против прошлого
            SpendCard(tint = violet) {
                CardHeader(Icons.Rounded.ShowChart, stringResource(R.string.vs_previous), violet) {
                    if (prevSpent > 0) {
                        val change = ((spent - prevSpent) / prevSpent * 100).roundToInt()
                        StatusPill((if (change > 0) "↑ " else "↓ ") + "${kotlin.math.abs(change)}%", if (change > 0) Palette.coral else Palette.income)
                    }
                }
                BigAmount(spent, base, 38.sp)
                Spacer(Modifier.height(DS.s12))
                if (period == Period.month) {
                    val now = d.cumulative(span); val before = d.cumulative(prev)
                    val todayIndex = if (System.currentTimeMillis() in span) java.time.temporal.ChronoUnit.DAYS.between(span.start.toDate(), LocalDate.now()).toInt() else now.size - 1
                    CumulativeChart(now.take(todayIndex + 1), before, now.size, violet, Modifier.fillMaxWidth().height(150.dp).semantics {
                        contentDescription = "${Money.format(spent, base)} / ${Money.format(prevSpent, base)}"
                    })
                    Spacer(Modifier.height(DS.s6))
                    Row { Legend(violet, stringResource(R.string.this_period)); Spacer(Modifier.width(DS.s16)); Legend(c.tertiary, stringResource(R.string.previous_period, Money.format(prevSpent, base, false)), dashed = true) }
                } else Text(stringResource(R.string.previous_period, Money.format(prevSpent, base, false)), color = c.secondary, style = MaterialTheme.typography.bodySmall)
            }

            Row(horizontalArrangement = Arrangement.spacedBy(DS.s10)) {
                Stat(Modifier.weight(1f), stringResource(R.string.expenses), Money.short(spent, base), Palette.coral)
                Stat(Modifier.weight(1f), stringResource(R.string.incomes), Money.short(earned, base), Palette.income)
                Stat(Modifier.weight(1f), stringResource(R.string.saved), Money.short(earned - spent, base), Palette.blue)
            }

            // Категории
            val cats = d.byCategory(span)
            SpendCard {
                CardHeader(Icons.Rounded.PieChart, stringResource(R.string.by_category), violet)
                if (cats.isEmpty()) Text(stringResource(R.string.no_expenses_period), color = c.secondary)
                cats.forEach { s ->
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(vertical = DS.s6)) {
                        CategoryIcon(s.category, 36.dp)
                        Spacer(Modifier.width(DS.s12))
                        Column(Modifier.weight(1f)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(s.category.name, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f), maxLines = 1)
                                Text("${(s.share * 100).roundToInt()}%", color = c.tertiary, style = MaterialTheme.typography.labelMedium)
                                Spacer(Modifier.width(DS.s8))
                                Text(Money.format(s.amount, base), fontWeight = FontWeight.SemiBold, style = NumberStyle)
                            }
                            Spacer(Modifier.height(5.dp))
                            Bar(s.share, Palette.hex(s.category.colorHex))
                        }
                    }
                }
            }

            // Магазины
            val shops = d.byMerchant(span).take(5)
            if (shops.isNotEmpty()) SpendCard {
                CardHeader(Icons.Rounded.Storefront, stringResource(R.string.top_merchants), Palette.blue)
                shops.forEach { m ->
                    Row(Modifier.padding(vertical = 5.dp)) {
                        Text(m.name, modifier = Modifier.weight(1f), fontWeight = FontWeight.Medium)
                        Text("×${m.count}", color = c.tertiary, style = MaterialTheme.typography.labelMedium)
                        Spacer(Modifier.width(DS.s10))
                        Text(Money.format(m.amount, base), fontWeight = FontWeight.SemiBold, style = NumberStyle)
                    }
                }
            }

            // Оценка финансов
            val score = d.score()
            SpendCard(onClick = { open("budgets") }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(64.dp), contentAlignment = Alignment.Center) {
                        ProgressRing(score / 10.0, Modifier.fillMaxSize(), 7.dp, if (score >= 7) Palette.income else if (score >= 4) Palette.amber else Palette.coral)
                        Text("$score", fontWeight = FontWeight.Bold, fontSize = 22.sp)
                    }
                    Spacer(Modifier.width(DS.s14))
                    Column {
                        Text(stringResource(R.string.fin_health, stringResource(if (score >= 7) R.string.health_good else if (score >= 4) R.string.health_ok else R.string.health_bad)),
                            fontWeight = FontWeight.Bold)
                        Text(stringResource(if (earned > spent) R.string.health_tip_good else R.string.health_tip_bad), color = c.secondary, style = MaterialTheme.typography.bodySmall)
                    }
                }
            }
        }
    }
}

@Composable
private fun Stat(modifier: Modifier, title: String, value: String, tint: Color) {
    SpendCard(modifier, padding = DS.s12) {
        Text(title, color = tint, style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold, maxLines = 1)
        Text(value, style = MaterialTheme.typography.titleMedium.merge(NumberStyle), fontWeight = FontWeight.Bold, maxLines = 1)
    }
}

@Composable
private fun Legend(color: Color, text: String, dashed: Boolean = false) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Canvas(Modifier.size(14.dp, 2.dp)) {
            drawLine(color, Offset(0f, 1f), Offset(size.width, 1f), 2.dp.toPx(), pathEffect = if (dashed) PathEffect.dashPathEffect(floatArrayOf(4f, 4f)) else null)
        }
        Spacer(Modifier.width(6.dp))
        Text(text, style = MaterialTheme.typography.labelSmall, color = LocalSpend.current.secondary)
    }
}

/** Накопительный график: этот месяц сплошной с заливкой, прошлый — пунктир. */
@Composable
fun CumulativeChart(now: List<Double>, before: List<Double>, days: Int, tint: Color, modifier: Modifier) {
    val c = LocalSpend.current
    Canvas(modifier) {
        val max = (now + before).maxOrNull()?.coerceAtLeast(1.0) ?: 1.0
        fun x(i: Int) = size.width * i / (days - 1).coerceAtLeast(1)
        fun y(v: Double) = size.height - (v / max * size.height * 0.92).toFloat()
        for (g in 1..3) drawLine(c.line, Offset(0f, size.height * g / 4), Offset(size.width, size.height * g / 4), 1f)
        if (before.size > 1) {
            val p = Path().apply { before.forEachIndexed { i, v -> if (i == 0) moveTo(x(i), y(v)) else lineTo(x(i), y(v)) } }
            drawPath(p, c.tertiary, style = Stroke(2.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(10f, 8f))))
        }
        if (now.size > 1) {
            val line = Path().apply { now.forEachIndexed { i, v -> if (i == 0) moveTo(x(i), y(v)) else lineTo(x(i), y(v)) } }
            val fill = Path().apply { addPath(line); lineTo(x(now.size - 1), size.height); lineTo(0f, size.height); close() }
            drawPath(fill, Brush.verticalGradient(listOf(tint.copy(alpha = 0.35f), tint.copy(alpha = 0.02f))))
            drawPath(line, tint, style = Stroke(3.dp.toPx(), cap = StrokeCap.Round))
            drawCircle(tint, 5.dp.toPx(), Offset(x(now.size - 1), y(now.last())))
        }
    }
}
