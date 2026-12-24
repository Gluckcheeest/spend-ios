package com.gluckcheeest.spend.ui.screens

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.*
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Backspace
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.random.Random

// MARK: - Значок по названию

object GoalGuess {
    private val table: List<Triple<String, Long, List<String>>> = listOf(
        Triple("plane", 0x38BDF8, listOf("отпуск", "путешеств", "поездк", "отдых", "vacation", "trip", "travel", "holiday", "viaje", "vacacion", "voyage", "vacances",
            "демалыс", "саяхат", "відпустк", "подорож", "vacanț", "vacant", "călător", "calator", "japan", "япони")),
        Triple("shield", 0x34D399, listOf("подушк", "резерв", "запас", "emergency", "safety", "rainy", "emergencia", "urgence", "coussin", "қор", "rezerv", "urgenț", "urgent")),
        Triple("car", 0xFB923C, listOf("машин", "авто", " car", "coche", "voiture", "көлік", "mașin", "masin")),
        Triple("phone", 0xA78BFA, listOf("телефон", "айфон", "смартфон", "iphone", "phone", "teléfono", "telefono", "téléphone", "telefon")),
        Triple("laptop", 0x818CF8, listOf("ноутбук", "макбук", "компьютер", "laptop", "macbook", "computer", "portátil", "ordinateur")),
        Triple("house", 0xFBBF24, listOf("квартир", " дом", "жиль", "ипотек", "ремонт", "house", " home", "apartment", "flat", "casa", "piso", "maison", "appartement",
            "үй", "пәтер", "будин", "житл", "casă", "apartament")),
        Triple("gift", 0xFF6B5E, listOf("подар", "gift", "present", "regalo", "cadeau", "сыйлық", "подарун", "cadou")),
        Triple("ring", 0xF472B6, listOf("свадьб", "wedding", "boda", "mariage", " той ", "весілл", "nunt")),
        Triple("school", 0x818CF8, listOf("учеб", "обучен", "курс", "универ", "образован", "education", "course", "school", "university", "estudio", "étude",
            "оқу", "навчан", "освіт", "studii", "școal", "facultat")),
        Triple("paw", 0xFB7185, listOf("собак", " кот", "питом", "dog", " cat", " pet", "perro", "gato", "chien", " chat", "мысық", " ит ", "câine", "pisic")),
        Triple("child", 0xF9A8D4, listOf("ребён", "ребен", "малыш", "baby", "bebé", "bébé", "бала", "дитин", "copil", "bebe")),
        Triple("game", 0x22D3EE, listOf("playstation", "xbox", "nintendo", "приставк", "консол", "console", "ойын")),
        Triple("bike", 0xA3E635, listOf("велосипед", "самокат", "bike", "bicycle", "bici", "vélo", "bicicl")),
        Triple("camera", 0x94A3B8, listOf("камер", "фотоаппарат", "camera", "cámara", "appareil photo", "aparat")),
        Triple("medical", 0xF87171, listOf("лечен", "зуб", "операц", "health", "dental", "salud", "santé", "емдеу", "лікуван", "sănăt", "dentist")),
    )

    fun guess(name: String): Pair<String, Long>? {
        val n = " " + name.lowercase() + " "
        if (n.isBlank() || name.trim().length < 2) return null
        return table.firstOrNull { (_, _, w) -> w.any { n.contains(it) } }?.let { it.first to it.second }
    }

    fun letter(name: String): String? = name.trim().firstOrNull()?.uppercase()
}

data class GoalIdea(val name: Int, val icon: String, val color: Long)
val goalIdeas = listOf(
    GoalIdea(R.string.goal_idea_trip, "plane", 0x38BDF8), GoalIdea(R.string.goal_idea_cushion, "shield", 0x34D399),
    GoalIdea(R.string.goal_idea_car, "car", 0xFB923C), GoalIdea(R.string.goal_idea_phone, "phone", 0xA78BFA),
    GoalIdea(R.string.goal_idea_home, "house", 0xFBBF24), GoalIdea(R.string.goal_idea_gifts, "gift", 0xFF6B5E),
)

/** Сколько откладывать в месяц, чтобы успеть к сроку. */
fun Goal.perMonth(now: LocalDate = LocalDate.now()): Double? {
    val dl = deadline ?: return null
    if (isReached) return null
    val months = ChronoUnit.MONTHS.between(now, dl.toDate()).coerceAtLeast(1)
    return (target - saved).coerceAtLeast(0.0) / months
}

/** Пополнить или снять: сумма меняет накопленное, шаг пишется в историю. */
fun SpendStore.contribute(goalID: String, amount: Double, date: Long = System.currentTimeMillis()) = change { d ->
    d.copy(goals = d.goals.map { g ->
        if (g.id != goalID) g else {
            val a = if (amount < 0) -minOf(-amount, g.saved) else amount
            g.copy(saved = (g.saved + a).coerceAtLeast(0.0), steps = g.steps + GoalStep(a, date))
        }
    })
}

// MARK: - Значок, кольцо делений

@Composable
fun GoalBadge(iconName: String, name: String, color: Color, size: Dp = 92.dp) {
    val tint by animateColorAsState(color, spring(), label = "badge")
    val pop = remember { Animatable(1f) }
    LaunchedEffect(iconName) { pop.snapTo(0.82f); pop.animateTo(1f, spring(dampingRatio = 0.45f, stiffness = 380f)) }
    Box(Modifier.size(size * 1.25f), contentAlignment = Alignment.Center) {
        Canvas(Modifier.fillMaxSize().scale(pop.value)) {
            // «Печать»: круг с волнистым краем, как сургуч.
            val r = size.toPx() / 2; val c = center; val waves = 12
            val path = androidx.compose.ui.graphics.Path()
            for (i in 0..360) {
                val a = Math.toRadians(i.toDouble())
                val rr = r * (1 + 0.06 * sin(a * waves))
                val p = Offset(c.x + (rr * cos(a)).toFloat(), c.y + (rr * sin(a)).toFloat())
                if (i == 0) path.moveTo(p.x, p.y) else path.lineTo(p.x, p.y)
            }
            path.close()
            drawCircle(Brush.radialGradient(listOf(tint.copy(alpha = 0.35f), Color.Transparent), c, r * 1.6f), r * 1.6f, c)
            drawPath(path, Brush.linearGradient(listOf(tint, tint.copy(alpha = 0.75f)), Offset(c.x - r, c.y - r), Offset(c.x + r, c.y + r)))
        }
        val letter = GoalGuess.letter(name)
        if (iconName == "target" && letter != null) Text(letter, color = Color.White, fontSize = (size.value * 0.42f).sp, fontWeight = FontWeight.Bold, modifier = Modifier.scale(pop.value))
        else Icon(icon(iconName), null, tint = Color.White, modifier = Modifier.size(size * 0.4f).scale(pop.value))
    }
}

/** Круг из делений: заполненная часть — сколько собрано. */
@Composable
fun TickRing(progress: Double, modifier: Modifier, tint: Color, ticks: Int = 72, length: Dp = 18.dp) {
    val c = LocalSpend.current
    val anim by animateFloatAsState(progress.toFloat().coerceIn(0f, 1f), spring(dampingRatio = 0.8f, stiffness = 90f), label = "ticks")
    Canvas(modifier) {
        val r = size.minDimension / 2; val len = length.toPx()
        rotate(-90f) {
            for (i in 0 until ticks) {
                val a = 2 * Math.PI * i / ticks
                val on = i < (anim * ticks).roundToInt()
                val p1 = Offset(center.x + ((r - len) * cos(a)).toFloat(), center.y + ((r - len) * sin(a)).toFloat())
                val p2 = Offset(center.x + (r * cos(a)).toFloat(), center.y + (r * sin(a)).toFloat())
                drawLine(if (on) tint else c.raised, p1, p2, strokeWidth = 3.dp.toPx(), cap = StrokeCap.Round)
            }
        }
    }
}

// MARK: - Список целей

@Composable
fun GoalsScreen(store: SpendStore, onBack: () -> Unit, open: (String) -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var composing by remember { mutableStateOf<GoalIdea?>(null) }
    var composeOpen by remember { mutableStateOf(false) }
    val tint = Palette.coral
    val base = d.settings.baseCurrency
    val active = d.goals.filter { it.completedAt == null }.sortedWith(compareBy({ if (it.isReached) 0 else 1 }, { it.createdAt }))
    val done = d.goals.filter { it.completedAt != null }.sortedByDescending { it.completedAt }
    Page(stringResource(R.string.goals), tint, onBack, { AddAction(stringResource(R.string.add_goal)) { composing = null; composeOpen = true } }) {
        if (d.goals.isEmpty()) {
            SpendCard(tint = tint) { EmptyState(Icons.Rounded.TrackChanges, stringResource(R.string.no_goals_title), stringResource(R.string.no_goals_sub), tint, stringResource(R.string.add_goal)) { composing = null; composeOpen = true } }
            SectionLabel(stringResource(R.string.goal_ideas))
            SpendCard(padding = 0.dp) {
                goalIdeas.forEach { idea ->
                    SettingRow(icon(idea.icon), Palette.hex(idea.color), stringResource(idea.name)) { composing = idea; composeOpen = true }
                }
            }
            return@Page
        }
        SpendCard(tint = tint) {
            Text(stringResource(R.string.saved_for_goals), color = c.secondary)
            BigAmount(d.goals.sumOf { d.convert(it.saved, it.currency) }, base, 38.sp)
        }
        active.chunked(2).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(DS.s12), modifier = Modifier.height(IntrinsicSize.Min)) {
                row.forEach { g ->
                    val color = Palette.hex(g.colorHex)
                    SpendCard(Modifier.weight(1f).fillMaxHeight(), tint = color, onClick = { open("goal/${g.id}") }) {
                        Box(Modifier.size(64.dp), contentAlignment = Alignment.Center) {
                            ProgressRing(g.progress, Modifier.fillMaxSize(), 7.dp, color)
                            Icon(icon(if (g.isReached) "check" else g.icon), null, tint = color)
                        }
                        Spacer(Modifier.height(DS.s12))
                        Text(g.name, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleSmall, maxLines = 2)
                        Text("${Money.format(g.saved, g.currency, false)} / ${Money.format(g.target, g.currency, false)}", color = c.secondary, style = MaterialTheme.typography.bodySmall.merge(NumberStyle))
                        if (g.isReached) Text(stringResource(R.string.goal_collected_short), color = Palette.income, fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.bodySmall)
                        else g.perMonth()?.let { Text(stringResource(R.string.per_month_value, Money.format(it, g.currency, false)), color = color, fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.bodySmall) }
                    }
                }
                if (row.size == 1) Spacer(Modifier.weight(1f))
            }
        }
        if (done.isNotEmpty()) {
            SectionLabel(stringResource(R.string.goals_done))
            SpendCard(padding = DS.s12) {
                done.forEach { g ->
                    Row(Modifier.fillMaxWidth().clickable { open("goal/${g.id}") }.padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                        GoalBadge(g.icon, g.name, Palette.hex(g.colorHex), 30.dp)
                        Spacer(Modifier.width(DS.s10))
                        Column(Modifier.weight(1f)) {
                            Text(g.name, fontWeight = FontWeight.SemiBold, maxLines = 1)
                            Text(stringResource(R.string.goal_completed_on, g.completedAt!!.dateLabel()), color = c.secondary, style = MaterialTheme.typography.bodySmall)
                        }
                        Text(Money.format(g.saved, g.currency), color = Palette.income, fontWeight = FontWeight.SemiBold, style = NumberStyle)
                    }
                }
            }
        }
    }
    if (composeOpen) GoalComposer(store, composing) { composeOpen = false }
}

// MARK: - Новая цель

@Composable
fun GoalComposer(store: SpendStore, idea: GoalIdea?, initialName: String? = null, onClose: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val ideaName = idea?.let { stringResource(it.name) }
    var name by remember { mutableStateOf(ideaName ?: initialName ?: "") }
    var iconName by remember { mutableStateOf(idea?.icon ?: (initialName?.let { GoalGuess.guess(it)?.first } ?: "target")) }
    var color by remember { mutableLongStateOf(idea?.color ?: (initialName?.let { GoalGuess.guess(it)?.second } ?: 0xFF6B5EL)) }
    var auto by remember { mutableStateOf(true) }
    var target by remember { mutableDoubleStateOf(0.0) }
    var months by remember { mutableStateOf<Int?>(null) }
    var pad by remember { mutableStateOf(false) }
    val currency = d.settings.baseCurrency
    val created = stringResource(R.string.goal_created)
    fun rename(n: String) {
        name = n
        if (auto) GoalGuess.guess(n)?.let { (i, col) -> iconName = i; color = col } ?: run { iconName = "target" }
    }
    Dialog(onClose, DialogProperties(usePlatformDefaultWidth = false)) {
        Column(Modifier.fillMaxSize().background(c.bg).backdrop(Palette.hex(color)).statusBarsPadding().navigationBarsPadding().imePadding()) {
            PageTop(stringResource(R.string.add_goal), onClose)
            Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = DS.s16), verticalArrangement = Arrangement.spacedBy(DS.s12)) {
                Box(Modifier.fillMaxWidth().padding(top = DS.s8), contentAlignment = Alignment.Center) { GoalBadge(iconName, name, Palette.hex(color)) }
                Text(name.ifBlank { stringResource(R.string.goal_name) }, Modifier.fillMaxWidth(), textAlign = TextAlign.Center,
                    style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold, color = if (name.isBlank()) c.tertiary else c.ink)
                OutlinedTextField(name, ::rename, Modifier.fillMaxWidth(), singleLine = true, shape = RoundedCornerShape(18.dp),
                    placeholder = { Text(stringResource(R.string.goal_name)) },
                    trailingIcon = { if (name.isNotEmpty()) IconButton({ rename("") }) { Icon(Icons.Rounded.Cancel, stringResource(R.string.remove), tint = c.tertiary) } })
                if (name.isBlank()) Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s6)) {
                    goalIdeas.forEach { idea2 ->
                        val n = stringResource(idea2.name)
                        Chip(n, false, icon(idea2.icon)) { name = n; iconName = idea2.icon; color = idea2.color; auto = true }
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(DS.s10)) {
                    listOf(0xFF6B5EL, 0xFB923CL, 0xFBBF24L, 0x34D399L, 0x38BDF8L, 0x818CF8L, 0xA78BFAL, 0xF472B6L).forEach { col ->
                        Box(Modifier.size(30.dp).clip(CircleShape).background(Palette.hex(col)).clickable { color = col }, contentAlignment = Alignment.Center) {
                            if (col == color) Icon(Icons.Rounded.Check, null, tint = Color.White, modifier = Modifier.size(18.dp))
                        }
                    }
                }
                SpendCard(padding = 0.dp) {
                    SettingRow(Icons.Rounded.Flag, Palette.coral, stringResource(R.string.goal_target), if (target > 0) Money.format(target, currency) else stringResource(R.string.goal_set)) { pad = true }
                }
                SectionLabel(stringResource(R.string.goal_deadline))
                Row(horizontalArrangement = Arrangement.spacedBy(DS.s6), modifier = Modifier.horizontalScroll(rememberScrollState())) {
                    Chip(stringResource(R.string.goal_no_deadline), months == null) { months = null }
                    listOf(3, 6, 12, 24).forEach { m -> Chip(if (m < 12) stringResource(R.string.months_n, m) else androidx.compose.ui.res.pluralStringResource(R.plurals.years_short, m / 12, m / 12), months == m) { months = m } }
                }
                val perMonth = months?.takeIf { target > 0 }?.let { target / it }
                if (perMonth != null) Text(stringResource(R.string.goal_per_month_hint, Money.format(perMonth, currency)), color = c.secondary)
            }
            PrimaryButton(stringResource(R.string.goal_create), Modifier.fillMaxWidth().padding(DS.s16), enabled = name.isNotBlank() && target > 0) {
                val deadline = months?.let { LocalDate.now().plusMonths(it.toLong()).startMillis() }
                store.change { it.copy(goals = it.goals + Goal(name = name.trim(), target = target, currency = currency, icon = iconName, colorHex = color, deadline = deadline)) }
                store.show(created)
                onClose()
            }
        }
    }
    if (pad) AmountPad(stringResource(R.string.goal_target), currency, target.takeIf { it > 0 },
        quick = listOf(roundUnit(currency) * 5, roundUnit(currency) * 10, roundUnit(currency) * 50).map { Money.format(it, currency, false) to it },
        hint = { v -> d.settings.hourlyRate?.takeIf { it > 0 && v > 0 }?.let { r -> stringResource(R.string.hours_of_work, (d.convert(v, currency) / r).roundToInt()) } }) { v -> pad = false; if (v != null) target = v }
}

fun roundUnit(code: String) = when (code) {
    "RUB", "KZT", "UAH", "JPY", "HUF", "INR", "THB", "TRY", "CZK" -> 1_000.0
    "RON", "PLN", "SEK", "NOK", "DKK", "CNY", "MDL", "GEL", "AED" -> 500.0
    else -> 100.0
}

// MARK: - Клавиатура суммы

/** Окно суммы: крупная сумма, быстрые суммы, строка-подсказка, клавиатура. Общая для цели и пополнения. */
@Composable
fun AmountPad(
    title: String, currency: String, initial: Double?, quick: List<Pair<String, Double>> = emptyList(),
    hint: @Composable (Double) -> String? = { null }, top: (@Composable () -> Unit)? = null, bottom: (@Composable () -> Unit)? = null,
    confirm: String? = null, onResult: (Double?) -> Unit,
) {
    val c = LocalSpend.current
    var text by remember { mutableStateOf(initial?.let { if (it % 1.0 == 0.0) it.toLong().toString() else "%.2f".format(java.util.Locale.ROOT, it) } ?: "") }
    val value = text.toDoubleOrNull() ?: 0.0
    val haptic = LocalHapticFeedback.current
    fun tap(k: String) {
        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        text = when (k) {
            "⌫" -> text.dropLast(1)
            "." -> if (text.contains('.')) text else (text.ifEmpty { "0" } + ".")
            else -> if (text.substringAfter('.', "").length >= 2 && text.contains('.') || text.length >= 9) text else if (text == "0") k else text + k
        }
    }
    Dialog({ onResult(null) }, DialogProperties(usePlatformDefaultWidth = false)) {
        Column(Modifier.fillMaxSize().background(c.bg).statusBarsPadding().navigationBarsPadding().padding(DS.s16), horizontalAlignment = Alignment.CenterHorizontally) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                IconButton({ onResult(null) }) { Icon(Icons.Rounded.Close, stringResource(R.string.cancel)) }
                Text(title, Modifier.weight(1f), textAlign = TextAlign.Center, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleMedium, maxLines = 1)
                IconButton({ if (value > 0) onResult(value) }, enabled = value > 0) { Icon(Icons.Rounded.Check, stringResource(R.string.save)) }
            }
            Spacer(Modifier.weight(1f))
            BigAmount(value, currency, 56.sp, color = if (value > 0) c.ink else c.tertiary)
            top?.invoke()
            hint(value)?.let { Text(it, color = c.secondary, textAlign = TextAlign.Center, modifier = Modifier.padding(top = DS.s6)) }
            if (quick.isNotEmpty()) Row(Modifier.padding(top = DS.s12).horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s8)) {
                quick.forEach { (label, v) -> Chip(label, false) { text = if (v % 1.0 == 0.0) v.toLong().toString() else "%.2f".format(java.util.Locale.ROOT, v) } }
            }
            Spacer(Modifier.weight(1f))
            bottom?.invoke()
            Spacer(Modifier.height(DS.s10))
            listOf(listOf("1", "2", "3"), listOf("4", "5", "6"), listOf("7", "8", "9"), listOf(".", "0", "⌫")).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(DS.s8), modifier = Modifier.padding(bottom = DS.s8)) {
                    row.forEach { k ->
                        Box(Modifier.weight(1f).height(54.dp).clip(RoundedCornerShape(16.dp)).background(c.raised).clickable(role = Role.Button) { tap(k) }
                            .semantics { if (k == "⌫") contentDescription = "⌫" }, contentAlignment = Alignment.Center) {
                            if (k == "⌫") Icon(Icons.AutoMirrored.Rounded.Backspace, null, tint = c.ink)
                            else Text(if (k == ".") java.text.DecimalFormatSymbols.getInstance().decimalSeparator.toString() else k, fontSize = 24.sp, fontWeight = FontWeight.Medium)
                        }
                    }
                }
            }
            PrimaryButton(confirm ?: stringResource(R.string.save), Modifier.fillMaxWidth(), enabled = value > 0) { onResult(value) }
        }
    }
}

// MARK: - Цель подробно

@Composable
fun GoalDetailScreen(store: SpendStore, id: String, onBack: () -> Unit, startPad: Boolean = false, startCelebrate: Boolean = false) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val g = d.goals.firstOrNull { it.id == id } ?: run { Page(stringResource(R.string.goals), Palette.coral, onBack) {}; return }
    val tint = Palette.hex(g.colorHex)
    var pad by remember { mutableStateOf<Boolean?>(if (startPad) true else null) }
    var celebrate by remember { mutableStateOf(startCelebrate) }
    var confirmDelete by remember { mutableStateOf(false) }
    val reachedMsg = stringResource(R.string.goal_reached_toast)
    val savedMsg = stringResource(R.string.goal_saved_toast)
    val reopened = stringResource(R.string.goal_reopened)
    Page(g.name, tint, onBack, { IconButton({ confirmDelete = true }) { Icon(Icons.Rounded.DeleteOutline, stringResource(R.string.delete)) } }) {
        Box(Modifier.fillMaxWidth().padding(vertical = DS.s8), contentAlignment = Alignment.Center) {
            TickRing(g.progress, Modifier.size(240.dp), tint)
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Icon(icon(if (g.isReached) "check" else g.icon), null, tint = tint, modifier = Modifier.size(30.dp))
                BigAmount(g.saved, g.currency, 36.sp)
                Text(stringResource(R.string.of_amount, Money.format(g.target, g.currency, false)), color = c.secondary)
                Text("${(g.progress * 100).roundToInt()}%", color = tint, fontWeight = FontWeight.Bold)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(DS.s10)) {
            InfoTile(stringResource(R.string.left), Money.format((g.target - g.saved).coerceAtLeast(0.0), g.currency, false), Modifier.weight(1f))
            g.perMonth()?.let { InfoTile(stringResource(R.string.goal_per_month), Money.format(it, g.currency, false), Modifier.weight(1f)) }
            g.deadline?.let { InfoTile(stringResource(R.string.goal_deadline), it.dateLabel(), Modifier.weight(1f)) }
        }
        when {
            g.completedAt != null -> Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                StatusPill(stringResource(R.string.goal_completed_on, g.completedAt.dateLabel()), Palette.income)
                TextButton({ store.change { dd -> dd.copy(goals = dd.goals.map { if (it.id == g.id) it.copy(completedAt = null) else it }) }; store.show(reopened) }) { Text(stringResource(R.string.goal_reopen)) }
            }
            g.isReached -> {
                Text(stringResource(R.string.goal_collected, Money.format(g.target, g.currency)), color = c.secondary, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center)
                HoldToConfirm(stringResource(R.string.goal_hold)) {
                    store.change { dd -> dd.copy(goals = dd.goals.map { if (it.id == g.id) it.copy(completedAt = System.currentTimeMillis()) else it }) }
                    celebrate = true
                }
            }
        }
        if (g.completedAt == null) Row(horizontalArrangement = Arrangement.spacedBy(DS.s10), verticalAlignment = Alignment.CenterVertically) {
            PrimaryButton(stringResource(R.string.goal_deposit), Modifier.weight(1f)) { pad = true }
            Box(Modifier.size(52.dp).clip(CircleShape).background(c.raised).clickable(enabled = g.saved > 0) { pad = false }, contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.Remove, stringResource(R.string.goal_withdraw), tint = if (g.saved > 0) c.ink else c.tertiary)
            }
        }
        if (g.steps.isNotEmpty()) SpendCard {
            CardHeader(Icons.Rounded.History, stringResource(R.string.goal_history), tint)
            g.steps.sortedByDescending { it.date }.take(30).forEach { s ->
                Row(Modifier.padding(vertical = 5.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(if (s.amount >= 0) Icons.Rounded.ArrowCircleDown else Icons.Rounded.ArrowCircleUp, null, tint = if (s.amount >= 0) Palette.income else Palette.coral, modifier = Modifier.size(20.dp))
                    Spacer(Modifier.width(DS.s10))
                    Text(s.date.dateLabel(), Modifier.weight(1f))
                    Text((if (s.amount >= 0) "+" else "−") + Money.format(kotlin.math.abs(s.amount), g.currency), fontWeight = FontWeight.SemiBold, style = NumberStyle)
                }
            }
        }
    }
    pad?.let { deposit -> GoalPad(store, g, deposit) { v, date ->
        pad = null
        if (v != null) {
            val was = g.isReached
            store.contribute(g.id, v, date)
            val now = store.value.goals.firstOrNull { it.id == g.id }?.isReached == true
            store.show(if (!was && now) reachedMsg else savedMsg)
        }
    } }
    if (celebrate) Celebration(g, tint) { celebrate = false }
    if (confirmDelete) AlertDialog({ confirmDelete = false }, title = { Text(stringResource(R.string.delete)) }, text = { Text(g.name) },
        confirmButton = { TextButton({ confirmDelete = false; store.change { dd -> dd.copy(goals = dd.goals.filterNot { it.id == g.id }) }; onBack() }) { Text(stringResource(R.string.delete), color = Palette.coral) } },
        dismissButton = { TextButton({ confirmDelete = false }) { Text(stringResource(R.string.cancel)) } })
}

@Composable
private fun InfoTile(title: String, value: String, modifier: Modifier) {
    val c = LocalSpend.current
    Column(modifier.clip(RoundedCornerShape(16.dp)).background(c.card).padding(vertical = DS.s12, horizontal = DS.s8), horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, fontWeight = FontWeight.Bold, maxLines = 1, style = NumberStyle)
        Text(title, color = c.secondary, style = MaterialTheme.typography.labelSmall, maxLines = 1)
    }
}

/** Пополнить или снять: быстрые суммы, дата, кольцо «станет». */
@Composable
fun GoalPad(store: SpendStore, g: Goal, depositStart: Boolean, onResult: (Double?, Long) -> Unit) {
    val c = LocalSpend.current
    var deposit by remember { mutableStateOf(depositStart) }
    var daysBack by remember { mutableIntStateOf(0) }
    val tint = Palette.hex(g.colorHex)
    val left = (g.target - g.saved).coerceAtLeast(0.0)
    val quick = buildList {
        if (deposit) {
            g.perMonth()?.takeIf { it in 0.01..left }?.let { add(stringResource(R.string.goal_per_month) to it) }
            if (left > 0) add(stringResource(R.string.goal_rest) to left)
            if (left > 1) add(stringResource(R.string.goal_half) to left / 2)
        } else if (g.saved > 0) { add(stringResource(R.string.goal_half) to g.saved / 2); add(stringResource(R.string.goal_all) to g.saved) }
    }
    val collected = stringResource(R.string.goal_will_reach)
    val becomes = @Composable { v: Double ->
        val after = if (deposit) g.saved + v else (g.saved - v).coerceAtLeast(0.0)
        if (deposit && g.target > 0 && after >= g.target) collected else stringResource(R.string.goal_becomes, Money.format(after, g.currency), Money.format(g.target, g.currency))
    }
    AmountPad(if (deposit) stringResource(R.string.top_up_goal, g.name) else stringResource(R.string.goal_withdraw_from, g.name), g.currency, null, quick, hint = { becomes(it) },
        bottom = {
            Row(horizontalArrangement = Arrangement.spacedBy(DS.s8), verticalAlignment = Alignment.CenterVertically) {
                Segments(deposit, listOf(true to stringResource(R.string.goal_deposit), false to stringResource(R.string.goal_withdraw)), { deposit = it }, Modifier.weight(1f))
                Chip(when (daysBack) { 0 -> stringResource(R.string.today); 1 -> stringResource(R.string.yesterday); else -> LocalDate.now().minusDays(daysBack.toLong()).startMillis().dateLabel() },
                    false, Icons.Rounded.CalendarToday) { daysBack = (daysBack + 1) % 8 }
            }
        },
        confirm = if (deposit) stringResource(R.string.goal_deposit) else stringResource(R.string.goal_withdraw)) { v ->
        val date = if (daysBack == 0) System.currentTimeMillis() else LocalDate.now().minusDays(daysBack.toLong()).startMillis() + 12 * 3_600_000L
        onResult(v?.let { if (deposit) it else -minOf(it, g.saved) }, date)
    }
}

// MARK: - Удержать, чтобы завершить

@Composable
fun HoldToConfirm(title: String, durationMs: Int = 1100, onDone: () -> Unit) {
    val c = LocalSpend.current
    val haptic = LocalHapticFeedback.current
    val progress = remember { Animatable(0f) }
    val scope = rememberCoroutineScope()
    Box(
        Modifier.fillMaxWidth().height(56.dp).clip(CircleShape).background(c.raised)
            .semantics { role = Role.Button; contentDescription = title; onClick { onDone(); true } }
            .pointerInput(Unit) {
                awaitEachGesture {
                    awaitFirstDown()
                    haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    val job = scope.launch {
                        progress.animateTo(1f, tween(durationMs, easing = LinearEasing))
                        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                        onDone()
                        progress.snapTo(0f)
                    }
                    waitForUpOrCancellation()
                    if (progress.value < 1f) { job.cancel(); scope.launch { progress.animateTo(0f, spring()) } }
                }
            },
        contentAlignment = Alignment.CenterStart,
    ) {
        Box(Modifier.fillMaxHeight().fillMaxWidth(progress.value).clip(CircleShape).background(c.control))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Rounded.TouchApp, null, tint = if (progress.value > 0.5f) c.onControl else c.ink, modifier = Modifier.size(20.dp))
            Spacer(Modifier.width(DS.s8))
            Text(title, fontWeight = FontWeight.Bold, color = if (progress.value > 0.5f) c.onControl else c.ink)
        }
    }
}

// MARK: - Праздник

@Composable
fun Celebration(g: Goal, tint: Color, onClose: () -> Unit) {
    val c = LocalSpend.current
    val appear = remember { Animatable(0.3f) }
    val time = remember { Animatable(0f) }
    LaunchedEffect(Unit) {
        launch { appear.animateTo(1f, spring(dampingRatio = 0.5f, stiffness = 200f)) }
        time.animateTo(1f, tween(4500, easing = LinearEasing))
    }
    val pieces = remember { List(90) { floatArrayOf(Random.nextFloat(), Random.nextFloat() * 0.25f, 0.25f + Random.nextFloat() * 0.35f, Random.nextFloat() * 2 - 1, Random.nextInt(5).toFloat(), Random.nextFloat() * 360) } }
    val colors = listOf(tint, Palette.coral, Palette.amber, Palette.blue, Color.White)
    Dialog(onClose, DialogProperties(usePlatformDefaultWidth = false)) {
        Box(Modifier.fillMaxSize().background(c.bg)) {
            Canvas(Modifier.fillMaxSize()) {
                drawCircle(Brush.radialGradient(listOf(tint.copy(alpha = 0.45f * appear.value), Color.Transparent), center, size.minDimension), size.minDimension, center)
                // Расходящееся кольцо от значка.
                val ring = (time.value * 3f).coerceAtMost(1f)
                drawCircle(tint.copy(alpha = (1 - ring) * 0.8f), 80.dp.toPx() + ring * size.minDimension * 0.45f, Offset(center.x, size.height * 0.4f), style = androidx.compose.ui.graphics.drawscope.Stroke(3.dp.toPx()))
                val t = time.value * 4.5f
                pieces.forEach { p ->
                    val life = t - p[1]
                    if (life <= 0) return@forEach
                    val y = -0.05f + life * p[2]
                    if (y > 1.1f) return@forEach
                    val x = p[0] + sin(life * 2 + p[0] * 10) * 0.04f + p[3] * 0.08f * life
                    rotate(p[5] + life * 300, Offset(x * size.width, y * size.height)) {
                        drawRect(colors[p[4].toInt()], Offset(x * size.width, y * size.height), androidx.compose.ui.geometry.Size(10.dp.toPx(), 5.dp.toPx()))
                    }
                }
            }
            Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().padding(DS.s24), horizontalAlignment = Alignment.CenterHorizontally) {
                Spacer(Modifier.weight(1f))
                Box(Modifier.scale(appear.value)) { GoalBadge(g.icon, g.name, tint, 120.dp) }
                Spacer(Modifier.height(DS.s20))
                Text(stringResource(R.string.goal_complete_title), style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
                Text(stringResource(R.string.goal_complete_sub, Money.format(g.saved, g.currency), g.name), color = c.secondary, textAlign = TextAlign.Center, modifier = Modifier.padding(top = DS.s8))
                Spacer(Modifier.weight(1f))
                PrimaryButton(stringResource(R.string.goal_thanks), Modifier.fillMaxWidth(), onClick = onClose)
            }
        }
    }
}
