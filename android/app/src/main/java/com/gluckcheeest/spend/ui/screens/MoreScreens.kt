package com.gluckcheeest.spend.ui.screens

import android.content.ClipboardManager
import android.content.Context
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.TrendingDown
import androidx.compose.material.icons.automirrored.rounded.TrendingUp
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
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
import java.time.LocalDate
import java.time.format.TextStyle
import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlinx.coroutines.launch

private fun fmtD(v: Double) = if (v % 1.0 == 0.0) v.toLong().toString() else "%.2f".format(v)

// MARK: - Поездки

@Composable
fun TripsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var adding by remember { mutableStateOf(false) }
    val active = d.trips.firstOrNull { it.id == d.settings.activeTripID }
    Page(stringResource(R.string.trips), Palette.sky, onBack, { AddAction(stringResource(R.string.add_trip)) { adding = true } }) {
        if (active != null) {
            val spent = d.tripSpent(active)
            val day = ((System.currentTimeMillis() - active.start) / 86_400_000L + 1).toInt().coerceAtLeast(1)
            val days = ((active.end - active.start) / 86_400_000L + 1).toInt().coerceAtLeast(1)
            SpendCard(tint = Palette.sky) {
                CardHeader(Icons.Rounded.Flight, stringResource(R.string.trip_active), Palette.sky) { StatusPill(stringResource(R.string.day_of, day.coerceAtMost(days), days), Palette.sky) }
                Text("${active.flag} ${active.name}", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                BigAmount(spent, active.currency, 36.sp)
                active.budget?.let { b ->
                    Text(stringResource(R.string.of_amount, Money.format(b, active.currency, false)), color = c.secondary)
                    Spacer(Modifier.height(6.dp)); Bar(spent / b, if (spent > b) Palette.coral else Palette.sky)
                    Text(stringResource(R.string.trip_per_day, Money.format(((b - spent) / (days - day + 1).coerceAtLeast(1)).coerceAtLeast(0.0), active.currency)), color = c.secondary, style = MaterialTheme.typography.bodySmall, modifier = Modifier.padding(top = 6.dp))
                }
                Spacer(Modifier.height(DS.s10))
                SecondaryButton(stringResource(R.string.trip_finish), Modifier.fillMaxWidth()) { store.settings { it.copy(activeTripID = null) } }
            }
            val cats = d.txns.filter { it.tripID == active.id && it.kind == TxKind.expense }.groupBy { d.topCategory(it.categoryID) }
                .mapValues { e -> e.value.sumOf { d.convert(it.amount, it.currency, active.currency) } }.toList().sortedByDescending { it.second }
            if (cats.isNotEmpty()) SpendCard {
                CardHeader(Icons.Rounded.PieChart, stringResource(R.string.by_category), Palette.sky)
                cats.forEach { (cat, v) -> Row(Modifier.padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) { CategoryIcon(cat, 30.dp); Spacer(Modifier.width(DS.s10)); Text(cat?.name ?: "—", Modifier.weight(1f)); Text(Money.format(v, active.currency), style = NumberStyle) } }
            }
        }
        if (d.trips.isEmpty()) SpendCard { EmptyState(Icons.Rounded.Luggage, stringResource(R.string.no_trips_title), stringResource(R.string.no_trips_sub), Palette.sky, stringResource(R.string.add_trip)) { adding = true } }
        d.trips.filter { it.id != active?.id }.sortedByDescending { it.start }.forEach { t ->
            SpendCard(onClick = { store.settings { it.copy(activeTripID = t.id) } }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(t.flag, fontSize = 28.sp); Spacer(Modifier.width(DS.s12))
                    Column(Modifier.weight(1f)) {
                        Text(t.name, fontWeight = FontWeight.SemiBold)
                        Text("${t.start.dateLabel()} – ${t.end.dateLabel()}", color = c.secondary, style = MaterialTheme.typography.bodySmall)
                    }
                    Text(Money.format(d.tripSpent(t), t.currency, false), fontWeight = FontWeight.Bold, style = NumberStyle)
                }
            }
        }
    }
    if (adding) NameAmountDialog(stringResource(R.string.add_trip), stringResource(R.string.trip_budget), namePlaceholder = stringResource(R.string.trip_where)) { name, amount ->
        adding = false
        if (name != null) {
            val t = Trip(name = name, currency = store.value.settings.baseCurrency, budget = amount, start = LocalDate.now().startMillis(), end = LocalDate.now().plusDays(7).startMillis())
            store.change { it.copy(trips = it.trips + t, settings = it.settings.copy(activeTripID = t.id)) }
        }
    }
}

// MARK: - Семья

@Composable
fun FamilyScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val me = d.family.myName.ifBlank { d.settings.userName.ifBlank { stringResource(R.string.me) } }
    var addMember by remember { mutableStateOf(false) }
    var addTxn by remember { mutableStateOf<String?>(null) }
    val s = d.budgetSpan
    val base = d.settings.baseCurrency
    Page(stringResource(R.string.family), Palette.violet, onBack) {
        if (!d.family.enabled) {
            SpendCard(tint = Palette.violet) {
                EmptyState(Icons.Rounded.Groups, stringResource(R.string.family_title), stringResource(R.string.family_sub), Palette.violet, stringResource(R.string.family_start)) {
                    store.change { it.copy(family = it.family.copy(enabled = true, name = it.family.name.ifBlank { "Embera" }, myName = me)) }
                }
            }
            return@Page
        }
        val members = FamilyMath.members(d, me)
        val paid = FamilyMath.paid(d, me, s)
        val total = paid.values.sum()
        val w = FamilyMath.weights(d, members)
        SpendCard(tint = Palette.violet) {
            Text(stringResource(R.string.family_shared_month).uppercase(), style = MaterialTheme.typography.labelSmall, color = Palette.violet, fontWeight = FontWeight.Bold)
            BigAmount(total, base, 36.sp)
            Spacer(Modifier.height(DS.s8))
            members.forEach { m ->
                val p = paid[m] ?: 0.0
                val fair = total * (w[m] ?: 0.0)
                Row(Modifier.padding(vertical = 5.dp), verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(32.dp).clip(CircleShape).background(Palette.violet.copy(alpha = 0.2f)), contentAlignment = Alignment.Center) { Text(m.take(1).uppercase(), fontWeight = FontWeight.Bold, color = Palette.violet) }
                    Spacer(Modifier.width(DS.s10))
                    Column(Modifier.weight(1f)) {
                        Text(m, fontWeight = FontWeight.SemiBold)
                        Text(stringResource(R.string.family_fair, Money.format(fair, base)), color = c.secondary, style = MaterialTheme.typography.bodySmall)
                    }
                    Column(horizontalAlignment = Alignment.End) {
                        Text(Money.format(p, base), fontWeight = FontWeight.Bold, style = NumberStyle)
                        val diff = p - fair
                        if (abs(diff) > 0.5) Text((if (diff > 0) "+" else "−") + Money.format(abs(diff), base), color = if (diff > 0) Palette.income else Palette.coral, style = MaterialTheme.typography.labelSmall)
                    }
                }
            }
        }
        Segments(d.family.shareMode, listOf(0 to stringResource(R.string.share_equal), 1 to stringResource(R.string.share_income), 2 to stringResource(R.string.share_custom)), { m -> store.change { it.copy(family = it.family.copy(shareMode = m)) } })
        val moves = FamilyMath.moves(d, me, s)
        if (moves.isNotEmpty()) SpendCard(tint = Palette.income) {
            CardHeader(Icons.Rounded.SwapHoriz, stringResource(R.string.who_pays_whom), Palette.income)
            moves.forEach { mv -> Row(Modifier.padding(vertical = 4.dp)) { Text("${mv.from} → ${mv.to}", Modifier.weight(1f)); Text(Money.format(mv.amount, base), fontWeight = FontWeight.Bold, style = NumberStyle) } }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(DS.s8)) {
            SecondaryButton(stringResource(R.string.add_member), Modifier.weight(1f)) { addMember = true }
            if (members.size > 1) SecondaryButton(stringResource(R.string.add_their_expense), Modifier.weight(1f)) { addTxn = members.firstOrNull { it != me } }
        }
        val feed = (d.family.feed.map { Triple(it.author, it.title, it.amount to it.date) } +
            d.txns.filter { it.shared }.map { Triple(me, it.title.ifBlank { d.category(it.categoryID)?.name ?: "" }, it.amount to it.date) }).sortedByDescending { it.third.second }.take(15)
        if (feed.isNotEmpty()) SpendCard {
            CardHeader(Icons.Rounded.DynamicFeed, stringResource(R.string.family_feed), Palette.violet)
            feed.forEach { (a, t, v) -> Row(Modifier.padding(vertical = 4.dp)) { Column(Modifier.weight(1f)) { Text(t, fontWeight = FontWeight.SemiBold); Text("$a · ${v.second.dateLabel()}", color = c.secondary, style = MaterialTheme.typography.bodySmall) }; Text("−" + Money.format(v.first, base), style = NumberStyle) } }
        }
        Text(stringResource(R.string.family_hint), color = c.tertiary, style = MaterialTheme.typography.bodySmall)
    }
    if (addMember) NameAmountDialog(stringResource(R.string.add_member), stringResource(R.string.income_month), namePlaceholder = stringResource(R.string.name_placeholder)) { name, inc ->
        addMember = false
        if (name != null) store.change { it.copy(family = it.family.copy(members = (it.family.members + name).distinct(), incomes = if (inc != null) it.family.incomes + (name to inc) else it.family.incomes)) }
    }
    addTxn?.let { who ->
        NameAmountDialog(stringResource(R.string.add_their_expense) + " · " + who, stringResource(R.string.amount)) { title, amount ->
            addTxn = null
            if (title != null && amount != null) store.change { it.copy(family = it.family.copy(feed = it.family.feed + FamilyTxn(author = who, title = title, amount = amount, currency = it.settings.baseCurrency))) }
        }
    }
}

// MARK: - Отказ от привычки

@Composable
fun TrackersScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var adding by remember { mutableStateOf(false) }
    val base = d.settings.baseCurrency
    Page(stringResource(R.string.quit_habit), Palette.income, onBack, { AddAction(stringResource(R.string.add)) { adding = true } }) {
        SpendCard(tint = Palette.income) {
            Text(stringResource(R.string.saved_without_habits), color = c.secondary)
            BigAmount(d.trackers.sumOf { d.convert(it.saved(), it.currency) }, base, 38.sp, color = Palette.income)
        }
        if (d.trackers.isEmpty()) SpendCard { EmptyState(Icons.Rounded.SmokeFree, stringResource(R.string.quit_habit), stringResource(R.string.quit_sub), Palette.income, stringResource(R.string.add)) { adding = true } }
        d.trackers.forEach { t ->
            val days = t.days(); val next = t.nextMilestone()
            SpendCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(t.emoji, fontSize = 30.sp); Spacer(Modifier.width(DS.s12))
                    Column(Modifier.weight(1f)) {
                        Text(t.name, fontWeight = FontWeight.Bold)
                        Text(Money.format(t.saved(), t.currency), color = Palette.income, fontWeight = FontWeight.SemiBold)
                    }
                    Column(horizontalAlignment = Alignment.End) {
                        Text("$days", fontSize = 30.sp, fontWeight = FontWeight.Bold, color = Palette.income)
                        Text(stringResource(R.string.days), color = c.secondary, style = MaterialTheme.typography.labelSmall)
                    }
                }
                Spacer(Modifier.height(6.dp))
                Bar(days.toDouble() / next, Palette.income)
                Text(stringResource(R.string.next_milestone, next - days), color = c.secondary, style = MaterialTheme.typography.bodySmall, modifier = Modifier.padding(top = 4.dp))
                TextButton({ store.change { dd -> dd.copy(trackers = dd.trackers.map { if (it.id == t.id) it.copy(start = System.currentTimeMillis()) else it }) } }) { Text(stringResource(R.string.slipped)) }
            }
        }
    }
    if (adding) NameAmountDialog(stringResource(R.string.quit_habit), stringResource(R.string.cost_per_day)) { name, amount ->
        adding = false
        if (name != null && amount != null) store.change { it.copy(trackers = it.trackers + Tracker(name = name, dailyCost = amount, currency = it.settings.baseCurrency)) }
    }
}

// MARK: - Шаблоны и правила

@Composable
fun TemplatesScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var adding by remember { mutableStateOf(false) }
    val rec = stringResource(R.string.recorded)
    Page(stringResource(R.string.templates), Palette.violet, onBack, { AddAction(stringResource(R.string.add)) { adding = true } }) {
        Text(stringResource(R.string.templates_sub), color = c.secondary)
        if (d.templates.isEmpty()) SpendCard { EmptyState(Icons.Rounded.Bookmark, stringResource(R.string.templates), stringResource(R.string.templates_sub), Palette.violet, stringResource(R.string.add)) { adding = true } }
        d.templates.forEach { t ->
            SpendCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    CategoryIcon(d.category(t.categoryID)); Spacer(Modifier.width(DS.s12))
                    Column(Modifier.weight(1f)) { Text(t.name, fontWeight = FontWeight.SemiBold); Text(Money.format(t.amount, t.currency), color = c.secondary) }
                    FilledTonalButton({ store.add(Txn(amount = t.amount, currency = t.currency, accountID = t.accountID ?: d.defaultAccount?.id, categoryID = t.categoryID, merchant = t.name, source = "template")); store.show("$rec: ${t.name}") }) {
                        Icon(Icons.Rounded.Add, null); Text(stringResource(R.string.record))
                    }
                }
            }
        }
    }
    if (adding) NameAmountDialog(stringResource(R.string.templates), stringResource(R.string.amount)) { name, amount ->
        adding = false
        if (name != null && amount != null) store.change { it.copy(templates = it.templates + Template(name = name, amount = amount, currency = it.settings.baseCurrency, categoryID = Keywords.category(name))) }
    }
}

@Composable
fun RulesScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var text by remember { mutableStateOf("") }
    var cat by remember { mutableStateOf<String?>(null) }
    Page(stringResource(R.string.rules), Palette.cyan, onBack) {
        Text(stringResource(R.string.rules_sub), color = c.secondary)
        d.rules.forEach { r ->
            SpendCard(padding = DS.s12) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    CategoryIcon(d.category(r.categoryID), 34.dp); Spacer(Modifier.width(DS.s10))
                    Column(Modifier.weight(1f)) { Text("«${r.contains}»", fontWeight = FontWeight.SemiBold); Text(if (r.ignore) stringResource(R.string.rule_ignore) else "→ " + (d.category(r.categoryID)?.name ?: ""), color = c.secondary, style = MaterialTheme.typography.bodySmall) }
                    IconButton({ store.change { it.copy(rules = it.rules.filterNot { x -> x.id == r.id }) } }) { Icon(Icons.Rounded.Delete, stringResource(R.string.delete), tint = c.tertiary) }
                }
            }
        }
        SpendCard {
            CardHeader(Icons.Rounded.AddCircle, stringResource(R.string.new_rule), Palette.cyan)
            OutlinedTextField(text, { text = it }, Modifier.fillMaxWidth(), singleLine = true, placeholder = { Text(stringResource(R.string.rule_placeholder)) })
            Spacer(Modifier.height(DS.s8))
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s6)) {
                Chip(stringResource(R.string.rule_ignore), cat == "__ignore") { cat = "__ignore" }
                d.categories.filter { it.kind == TxKind.expense && it.parentID == null }.sortedBy { it.order }.forEach { k -> Chip(k.name, cat == k.id, icon(k.icon)) { cat = k.id } }
            }
            Spacer(Modifier.height(DS.s8))
            PrimaryButton(stringResource(R.string.add), Modifier.fillMaxWidth(), enabled = text.isNotBlank() && cat != null) {
                store.change { it.copy(rules = it.rules + Rule(contains = text.trim(), categoryID = cat.takeIf { c2 -> c2 != "__ignore" }, ignore = cat == "__ignore")) }
                text = ""; cat = null
            }
        }
    }
}

// MARK: - История изменений

@Composable
fun HistoryScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    Page(stringResource(R.string.history), Palette.violet, onBack) {
        if (d.history.isEmpty()) SpendCard { EmptyState(Icons.Rounded.History, stringResource(R.string.history), stringResource(R.string.history_empty), Palette.violet) }
        if (d.history.isNotEmpty()) SpendCard {
            d.history.take(100).forEach { e ->
                val (label, tint) = when (e.action) { "added" -> R.string.h_added to Palette.income; "edited" -> R.string.h_edited to Palette.amber; else -> R.string.h_deleted to Palette.coral }
                Row(Modifier.padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(8.dp).clip(CircleShape).background(tint)); Spacer(Modifier.width(DS.s10))
                    Column(Modifier.weight(1f)) { Text(e.title.ifBlank { "—" }, fontWeight = FontWeight.SemiBold); Text(stringResource(label) + " · " + e.date.dateLabel(), color = c.secondary, style = MaterialTheme.typography.bodySmall) }
                    if (e.amount != null && e.currency != null) Text(Money.format(e.amount, e.currency), style = NumberStyle)
                }
            }
        }
    }
}

// MARK: - Хотелки и поход в магазин

@Composable
fun WishlistScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var adding by remember { mutableStateOf(false) }
    val rate = d.settings.hourlyRate
    Page(stringResource(R.string.wishlist), Palette.magenta, onBack, { AddAction(stringResource(R.string.add)) { adding = true } }) {
        Text(stringResource(R.string.wishlist_sub), color = c.secondary)
        if (d.wishlist.isEmpty()) SpendCard { EmptyState(Icons.Rounded.Favorite, stringResource(R.string.wishlist), stringResource(R.string.wishlist_sub), Palette.magenta, stringResource(R.string.add)) { adding = true } }
        d.wishlist.sortedBy { it.bought }.forEach { w ->
            val waited = ((System.currentTimeMillis() - w.added) / 86_400_000L).toInt()
            SpendCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(w.name, fontWeight = FontWeight.SemiBold, color = if (w.bought) c.tertiary else c.ink)
                        Text(listOfNotNull(stringResource(R.string.waiting_days, waited), rate?.takeIf { it > 0 }?.let { stringResource(R.string.hours_of_work, (d.convert(w.price, w.currency) / it).roundToInt()) }).joinToString(" · "),
                            color = c.secondary, style = MaterialTheme.typography.bodySmall)
                    }
                    Text(Money.format(w.price, w.currency, false), fontWeight = FontWeight.Bold, style = NumberStyle)
                    Checkbox(w.bought, { on -> store.change { dd -> dd.copy(wishlist = dd.wishlist.map { if (it.id == w.id) it.copy(bought = on) else it }) } })
                }
            }
        }
    }
    if (adding) NameAmountDialog(stringResource(R.string.wishlist), stringResource(R.string.amount)) { name, amount ->
        adding = false
        if (name != null && amount != null) store.change { it.copy(wishlist = it.wishlist + WishItem(name = name, price = amount, currency = it.settings.baseCurrency)) }
    }
}

@Composable
fun ShoppingScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var text by remember { mutableStateOf("") }
    val base = d.settings.baseCurrency
    val total = d.shopping.filter { it.checked }.sumOf { (it.price ?: 0.0) * it.qty }
    val rec = stringResource(R.string.recorded)
    Page(stringResource(R.string.shopping), Palette.blue, onBack) {
        SpendCard(tint = Palette.blue) {
            Text(stringResource(R.string.in_cart), color = c.secondary)
            BigAmount(total, base, 36.sp)
            Text(stringResource(R.string.items_left, d.shopping.count { !it.checked }), color = c.secondary)
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            OutlinedTextField(text, { text = it }, Modifier.weight(1f), singleLine = true, placeholder = { Text(stringResource(R.string.shop_placeholder)) }, shape = RoundedCornerShape(16.dp))
            IconButton({ if (text.isNotBlank()) {
                val price = AmountParser.parse(text); val name = text.replace(Regex("""\d+([.,]\d+)?"""), "").trim()
                store.change { it.copy(shopping = it.shopping + ShopItem(name = name.ifBlank { text }, price = price)) }; text = "" } }) { Icon(Icons.Rounded.AddCircle, stringResource(R.string.add), tint = Palette.blue) }
        }
        if (d.shopping.isNotEmpty()) SpendCard(padding = DS.s8) {
            d.shopping.sortedBy { it.checked }.forEach { i ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Checkbox(i.checked, { on -> store.change { dd -> dd.copy(shopping = dd.shopping.map { if (it.id == i.id) it.copy(checked = on) else it }) } })
                    Text(i.name, Modifier.weight(1f), color = if (i.checked) c.tertiary else c.ink)
                    i.price?.let { Text(Money.format(it * i.qty, base), style = NumberStyle) }
                    IconButton({ store.change { dd -> dd.copy(shopping = dd.shopping.filterNot { it.id == i.id }) } }) { Icon(Icons.Rounded.Close, stringResource(R.string.remove), tint = c.tertiary) }
                }
            }
        }
        if (total > 0) PrimaryButton(stringResource(R.string.finish_shopping, Money.format(total, base)), Modifier.fillMaxWidth()) {
            store.add(Txn(amount = total, currency = base, accountID = d.defaultAccount?.id, categoryID = "food.super", source = "shopping"))
            store.change { it.copy(shopping = it.shopping.filterNot { s -> s.checked }) }
            store.show("$rec: ${Money.format(total, base)}")
        }
    }
}


// MARK: - Магазины, теги, SMS банка

@Composable
fun MerchantsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val base = d.settings.baseCurrency
    val all = d.txns.filter { it.kind == TxKind.expense && it.merchant.isNotBlank() }.groupBy { it.merchant }
        .map { (m, ts) -> Triple(m, ts.sumOf { d.base(it) }, ts) }.sortedByDescending { it.second }
    Page(stringResource(R.string.merchants), Palette.blue, onBack) {
        all.take(40).forEach { (m, sum, ts) ->
            SpendCard(padding = DS.s12) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    CategoryIcon(d.topCategory(ts.first().categoryID), 36.dp); Spacer(Modifier.width(DS.s10))
                    Column(Modifier.weight(1f)) { Text(m, fontWeight = FontWeight.SemiBold); Text(stringResource(R.string.times_avg, ts.size, Money.format(sum / ts.size, base, false)), color = c.secondary, style = MaterialTheme.typography.bodySmall) }
                    Text(Money.format(sum, base), fontWeight = FontWeight.Bold, style = NumberStyle)
                }
            }
        }
    }
}

@Composable
fun TagsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var open by remember { mutableStateOf<String?>(null) }
    val base = d.settings.baseCurrency
    Page(open?.let { "#$it" } ?: stringResource(R.string.tags), Palette.blue, { if (open != null) open = null else onBack() }) {
        val o = open
        if (o == null) {
            if (d.tags.isEmpty()) SpendCard { EmptyState(Icons.Rounded.Tag, stringResource(R.string.tags), stringResource(R.string.tags_sub), Palette.blue) }
            d.tags.forEach { (t, n) -> SpendCard(onClick = { open = t }, padding = DS.s12) { Row { Text("#$t", Modifier.weight(1f), fontWeight = FontWeight.SemiBold); Text("$n", color = c.secondary) } } }
        } else {
            val ts = d.txns.filter { o in it.tags }
            SpendCard(tint = Palette.blue) { BigAmount(ts.filter { it.kind == TxKind.expense }.sumOf { d.base(it) }, base, 36.sp); Text(stringResource(R.string.recap_ops, ts.size), color = c.secondary) }
            SpendCard { ts.sortedByDescending { it.date }.forEach { TxnRow(it, d) } }
        }
    }
}

@Composable
fun BankSmsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val ctx = LocalContext.current
    var text by remember { mutableStateOf("") }
    val parsed = BankSms.parse(text)
    val rec = stringResource(R.string.recorded)
    Page(stringResource(R.string.bank_sms), Palette.lime, onBack) {
        Text(stringResource(R.string.bank_sms_sub), color = c.secondary)
        OutlinedTextField(text, { text = it }, Modifier.fillMaxWidth().heightIn(min = 120.dp), placeholder = { Text("Plata card *4417 12,50 EUR LIDL 26.11.2026") }, shape = RoundedCornerShape(16.dp))
        SecondaryButton(stringResource(R.string.paste), Modifier.fillMaxWidth()) {
            (ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).primaryClip?.getItemAt(0)?.text?.let { text = it.toString() }
        }
        parsed?.let { p ->
            SpendCard(tint = Palette.lime) {
                Text(if (p.income) stringResource(R.string.income) else stringResource(R.string.expense), color = c.secondary)
                BigAmount(p.amount, p.currency ?: d.settings.baseCurrency, 34.sp)
                Text(p.merchant, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(DS.s8))
                PrimaryButton(stringResource(R.string.record), Modifier.fillMaxWidth()) {
                    store.add(Txn(kind = if (p.income) TxKind.income else TxKind.expense, amount = p.amount, currency = p.currency ?: d.settings.baseCurrency,
                        accountID = d.defaultAccount?.id, merchant = p.merchant, categoryID = if (p.income) "in.other" else Keywords.category(p.merchant) ?: "other", source = "bank"))
                    store.show("$rec: ${p.merchant}"); text = ""
                }
            }
        }
    }
}

// MARK: - Итоги года, неделя в историях

@Composable
fun YearRecapScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val r = d.yearRecap()
    val base = d.settings.baseCurrency
    val pages = buildList<Triple<String, String, String>> {
        add(Triple(stringResource(R.string.your_year, r.year), Money.format(r.spent, base, false), stringResource(R.string.recap_ops, r.count)))
        r.topCategory?.let { add(Triple(stringResource(R.string.recap_top_cat), it.name, "")) }
        r.topMerchant?.let { add(Triple(stringResource(R.string.recap_top_shop), it, "")) }
        r.busiestMonth?.let { add(Triple(stringResource(R.string.recap_busiest), java.time.Month.of(it).getDisplayName(TextStyle.FULL_STANDALONE, Locale.getDefault()).replaceFirstChar { c -> c.titlecase() }, "")) }
        add(Triple(stringResource(R.string.recap_calm), "${r.calmDays}", stringResource(R.string.days)))
        if (r.earned > 0) add(Triple(stringResource(R.string.recap_saved), "${((r.earned - r.spent) / r.earned * 100).roundToInt()}%", stringResource(R.string.of_income)))
    }
    StoryPager(stringResource(R.string.year_recap), pages, listOf(Palette.violet, Palette.blue, Palette.coral, Palette.income, Palette.indigo, Palette.amber), onBack)
}

@Composable
fun WeekStoriesScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val base = d.settings.baseCurrency
    val today = LocalDate.now()
    val s = Period.week.span(today.minusWeeks(1)); val prev = Period.week.span(today.minusWeeks(2))
    val spent = d.spent(s); val before = d.spent(prev)
    val ex = d.items(s)
    val byDay = ex.groupBy { it.date.toDate() }.mapValues { e -> e.value.sumOf { d.base(it) } }
    val calm = (0..6).map { s.start.toDate().plusDays(it.toLong()) }.firstOrNull { (byDay[it] ?: 0.0) < 1 }
    val pages = buildList<Triple<String, String, String>> {
        add(Triple(stringResource(R.string.your_week), Money.format(spent, base, false), Period.week.label(s.start.toDate())))
        if (before > 0) add(Triple(stringResource(R.string.vs_previous), (if (spent > before) "+" else "−") + "${abs(((spent - before) / before * 100)).roundToInt()}%", Money.format(before, base, false)))
        d.byCategory(s).firstOrNull()?.let { add(Triple(stringResource(R.string.recap_top_cat), it.category.name, Money.format(it.amount, base, false))) }
        ex.maxByOrNull { d.base(it) }?.let { add(Triple(stringResource(R.string.biggest_expense), Money.format(d.base(it), base, false), it.title)) }
        calm?.let { add(Triple(stringResource(R.string.calm_day), it.dayOfWeek.getDisplayName(TextStyle.FULL_STANDALONE, Locale.getDefault()).replaceFirstChar { c -> c.titlecase() }, "0 " + Money.symbol(base))) }
    }
    StoryPager(stringResource(R.string.week_stories), pages, listOf(Palette.indigo, Palette.violet, Palette.coral, Palette.amber, Palette.income), onBack)
}

@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
private fun StoryPager(title: String, pages: List<Triple<String, String, String>>, tints: List<Color>, onBack: () -> Unit) {
    val state = rememberPagerState { pages.size }
    Column(Modifier.fillMaxSize().background(Color.Black)) {
        PageTop(title, onBack)
        Row(Modifier.fillMaxWidth().padding(horizontal = DS.s16), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            repeat(pages.size) { i -> Box(Modifier.weight(1f).height(3.dp).clip(CircleShape).background(if (i <= state.currentPage) Color.White else Color.White.copy(alpha = 0.25f))) }
        }
        HorizontalPager(state, Modifier.weight(1f)) { i ->
            val (cap, big, sub) = pages[i]
            val tint = tints[i % tints.size]
            Column(
                Modifier.fillMaxSize().padding(DS.s16).clip(RoundedCornerShape(32.dp))
                    .background(Brush.linearGradient(listOf(tint, tint.copy(alpha = 0.45f), Color.Black))).padding(DS.s24),
                verticalArrangement = Arrangement.Bottom,
            ) {
                Text(cap, color = Color.White.copy(alpha = 0.85f), style = MaterialTheme.typography.titleMedium)
                Text(big, color = Color.White, fontSize = 46.sp, lineHeight = 50.sp, fontWeight = FontWeight.Bold)
                if (sub.isNotBlank()) Text(sub, color = Color.White.copy(alpha = 0.8f), style = MaterialTheme.typography.bodyLarge)
            }
        }
    }
}

// MARK: - Гарантии, карты лояльности, цены

@Composable
fun WarrantiesScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var adding by remember { mutableStateOf(false) }
    Page(stringResource(R.string.warranties), Palette.sky, onBack, { AddAction(stringResource(R.string.add)) { adding = true } }) {
        if (d.warranties.isEmpty()) SpendCard { EmptyState(Icons.Rounded.VerifiedUser, stringResource(R.string.warranties), stringResource(R.string.warranties_sub), Palette.sky, stringResource(R.string.add)) { adding = true } }
        d.warranties.sortedBy { it.bought }.forEach { w ->
            val end = w.bought.toDate().plusMonths(w.months.toLong())
            val left = java.time.temporal.ChronoUnit.DAYS.between(LocalDate.now(), end).toInt()
            SpendCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.VerifiedUser, null, tint = if (left > 30) Palette.income else if (left > 0) Palette.amber else c.tertiary); Spacer(Modifier.width(DS.s12))
                    Column(Modifier.weight(1f)) { Text(w.name, fontWeight = FontWeight.SemiBold); Text(if (left > 0) stringResource(R.string.warranty_left, left) else stringResource(R.string.warranty_over), color = c.secondary, style = MaterialTheme.typography.bodySmall) }
                    w.price?.let { Text(Money.format(it, w.currency, false), style = NumberStyle) }
                }
                Spacer(Modifier.height(6.dp))
                Bar(1 - left.coerceAtLeast(0) / (w.months * 30.4), if (left > 30) Palette.income else Palette.amber)
            }
        }
    }
    if (adding) NameAmountDialog(stringResource(R.string.warranties), stringResource(R.string.amount)) { name, amount ->
        adding = false
        if (name != null) store.change { it.copy(warranties = it.warranties + Warranty(name = name, bought = System.currentTimeMillis(), price = amount, currency = it.settings.baseCurrency)) }
    }
}

/** Штрихкод из ZXing — рисуется на телефоне, без сети. */
fun barcode(code: String, format: String, w: Int = 900, h: Int = 300): ImageBitmap? = runCatching {
    val f = runCatching { com.google.zxing.BarcodeFormat.valueOf(format) }.getOrDefault(com.google.zxing.BarcodeFormat.CODE_128)
    val (ww, hh) = if (f == com.google.zxing.BarcodeFormat.QR_CODE) 600 to 600 else w to h
    val m = com.google.zxing.MultiFormatWriter().encode(code, f, ww, hh)
    val px = IntArray(m.width * m.height) { i -> if (m.get(i % m.width, i / m.width)) android.graphics.Color.BLACK else android.graphics.Color.WHITE }
    android.graphics.Bitmap.createBitmap(px, m.width, m.height, android.graphics.Bitmap.Config.ARGB_8888).asImageBitmap()
}.getOrNull()

@Composable
fun LoyaltyScreen(store: SpendStore, onBack: () -> Unit, initialShown: Int? = null) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var adding by remember { mutableStateOf(false) }
    var shown by remember { mutableStateOf(initialShown?.let { d.loyalty.getOrNull(it) }) }
    Page(shown?.name ?: stringResource(R.string.loyalty), Palette.lime, { if (shown != null) shown = null else onBack() }, { if (shown == null) AddAction(stringResource(R.string.add)) { adding = true } }) {
        val s = shown
        if (s != null) {
            Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(24.dp)).background(Color.White).padding(DS.s20), contentAlignment = Alignment.Center) {
                barcode(s.code, s.format)?.let { Image(it, stringResource(R.string.barcode), Modifier.fillMaxWidth(), filterQuality = FilterQuality.None) }
            }
            Text(s.code, fontFamily = FontFamily.Monospace, modifier = Modifier.align(Alignment.CenterHorizontally))
            return@Page
        }
        if (d.loyalty.isEmpty()) SpendCard { EmptyState(Icons.Rounded.CreditCard, stringResource(R.string.loyalty), stringResource(R.string.loyalty_sub), Palette.lime, stringResource(R.string.add)) { adding = true } }
        d.loyalty.chunked(2).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(DS.s12)) {
                row.forEach { card ->
                    Column(Modifier.weight(1f).height(110.dp).clip(RoundedCornerShape(20.dp)).background(Brush.linearGradient(listOf(Palette.hex(card.colorHex), Palette.hex(card.colorHex).copy(alpha = 0.6f))))
                        .clickable { shown = card }.padding(DS.s14), verticalArrangement = Arrangement.SpaceBetween) {
                        Text(card.name, color = Color.White, fontWeight = FontWeight.Bold)
                        Text("•••• " + card.code.takeLast(4), color = Color.White.copy(alpha = 0.85f), fontFamily = FontFamily.Monospace)
                    }
                }
                if (row.size == 1) Spacer(Modifier.weight(1f))
            }
        }
    }
    if (adding) {
        var name by remember { mutableStateOf("") }; var code by remember { mutableStateOf("") }
        AlertDialog({ adding = false }, title = { Text(stringResource(R.string.loyalty)) },
            text = { Column(verticalArrangement = Arrangement.spacedBy(DS.s8)) {
                OutlinedTextField(name, { name = it }, singleLine = true, placeholder = { Text(stringResource(R.string.shop)) })
                OutlinedTextField(code, { code = it }, singleLine = true, placeholder = { Text(stringResource(R.string.card_code)) }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number))
            } },
            confirmButton = { TextButton({ store.change { it.copy(loyalty = it.loyalty + LoyaltyCard(name = name.trim(), code = code.trim(), format = if (code.length == 13 && code.all { ch -> ch.isDigit() }) "EAN_13" else "CODE_128",
                colorHex = listOf(0x60A5FAL, 0x34D399L, 0xF472B6L, 0xFB923CL, 0xA78BFAL).random())) }; adding = false }, enabled = name.isNotBlank() && code.isNotBlank()) { Text(stringResource(R.string.save)) } },
            dismissButton = { TextButton({ adding = false }) { Text(stringResource(R.string.cancel)) } })
    }
}

@Composable
fun PricesScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val info = d.priceInfo()
    Page(stringResource(R.string.prices), Palette.coral, onBack) {
        if (info.isEmpty()) SpendCard { EmptyState(Icons.Rounded.ShoppingBasket, stringResource(R.string.prices), stringResource(R.string.prices_sub), Palette.coral) }
        info.take(50).forEach { p ->
            SpendCard(padding = DS.s12) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(p.item, fontWeight = FontWeight.SemiBold)
                        Text(p.last.shop + " · " + p.last.date.dateLabel(), color = c.secondary, style = MaterialTheme.typography.bodySmall)
                        p.cheapest?.takeIf { it.first != p.last.shop }?.let { Text(stringResource(R.string.cheaper_at, it.first, Money.format(it.second, p.last.currency)), color = Palette.income, style = MaterialTheme.typography.bodySmall) }
                    }
                    Column(horizontalAlignment = Alignment.End) {
                        Text(Money.format(p.last.price, p.last.currency), fontWeight = FontWeight.Bold, style = NumberStyle)
                        p.change?.let { ch -> Text((if (ch > 0) "+" else "") + "%.1f%%".format(ch), color = if (ch > 0) Palette.coral else Palette.income, style = MaterialTheme.typography.labelSmall) }
                    }
                }
            }
        }
    }
}

// MARK: - Калькулятор кредита, работа, бизнес, активы

@Composable
fun LoanScreen(onBack: () -> Unit, currency: String) {
    val c = LocalSpend.current
    var price by remember { mutableStateOf("25000") }
    var down by remember { mutableStateOf(20f) }
    var rate by remember { mutableStateOf("7.5") }
    var years by remember { mutableIntStateOf(5) }
    var annuity by remember { mutableStateOf(true) }
    val p = AmountParser.parse(price) ?: 0.0
    val principal = p * (1 - down / 100)
    val l = loan(principal, AmountParser.parse(rate) ?: 0.0, years * 12, annuity)
    Page(stringResource(R.string.loan), Palette.sky, onBack) {
        SpendCard(tint = Palette.sky) {
            Text(stringResource(R.string.monthly_payment), color = c.secondary)
            BigAmount(l.monthly, currency, 38.sp)
            Row(horizontalArrangement = Arrangement.spacedBy(DS.s8), modifier = Modifier.padding(top = DS.s8)) {
                Column(Modifier.weight(1f).clip(RoundedCornerShape(14.dp)).background(Palette.coral.copy(alpha = 0.12f)).padding(DS.s10)) { Text(stringResource(R.string.overpay), color = c.secondary, style = MaterialTheme.typography.labelSmall); Text(Money.format(l.overpay, currency), color = Palette.coral, fontWeight = FontWeight.Bold) }
                Column(Modifier.weight(1f).clip(RoundedCornerShape(14.dp)).background(c.raised).padding(DS.s10)) { Text(stringResource(R.string.total_pay), color = c.secondary, style = MaterialTheme.typography.labelSmall); Text(Money.format(l.total, currency), fontWeight = FontWeight.Bold) }
            }
        }
        SpendCard {
            OutlinedTextField(price, { price = it }, Modifier.fillMaxWidth(), singleLine = true, label = { Text(stringResource(R.string.purchase)) }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal))
            Text(stringResource(R.string.down_payment, "${down.roundToInt()}%", Money.format(p * down / 100, currency, false)), modifier = Modifier.padding(top = DS.s8))
            Slider(down, { down = (it / 5).roundToInt() * 5f }, valueRange = 0f..90f)
            OutlinedTextField(rate, { rate = it }, Modifier.fillMaxWidth(), singleLine = true, label = { Text(stringResource(R.string.rate_year)) }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal))
            Spacer(Modifier.height(DS.s8))
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s6)) { listOf(1, 2, 3, 5, 10, 20).forEach { y -> Chip(androidx.compose.ui.res.pluralStringResource(R.plurals.years_short, y, y), years == y) { years = y } } }
            Spacer(Modifier.height(DS.s8))
            Segments(annuity, listOf(true to stringResource(R.string.annuity), false to stringResource(R.string.decreasing)), { annuity = it })
        }
    }
}

@Composable
fun WorkScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var editing by remember { mutableStateOf(false) }
    val rate = d.settings.hourlyRate
    val base = d.settings.baseCurrency
    Page(stringResource(R.string.work), Palette.sky, onBack) {
        SpendCard(tint = Palette.sky, onClick = { editing = true }) {
            Text(stringResource(R.string.my_hour), color = c.secondary)
            Text(rate?.let { Money.format(it, base) } ?: stringResource(R.string.not_set), fontSize = 34.sp, fontWeight = FontWeight.Bold)
            Text(stringResource(R.string.hour_hint), color = c.secondary, style = MaterialTheme.typography.bodySmall)
        }
        if (rate != null && rate > 0) {
            SpendCard {
                CardHeader(Icons.Rounded.Schedule, stringResource(R.string.month_in_hours), Palette.sky)
                Text(stringResource(R.string.hours_of_work, (d.spentThisMonth / rate).roundToInt()), fontSize = 28.sp, fontWeight = FontWeight.Bold)
                d.byCategory(d.budgetSpan).take(5).forEach { s -> Row(Modifier.padding(vertical = 4.dp)) { Text(s.category.name, Modifier.weight(1f)); Text(stringResource(R.string.hours_of_work, (s.amount / rate).roundToInt()), color = c.secondary) } }
            }
        }
    }
    if (editing) AmountDialog(stringResource(R.string.my_hour), rate) { v -> editing = false; if (v != null) store.settings { it.copy(hourlyRate = v.takeIf { it > 0 }) } }
}

@Composable
fun BusinessScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val base = d.settings.baseCurrency
    val tag = d.settings.businessTag.ifBlank { stringResource(R.string.demo_tag_business) }
    var editTax by remember { mutableStateOf(false) }
    var editTag by remember { mutableStateOf(false) }
    val s = d.budgetSpan
    val inc = d.items(s, TxKind.income).filter { tag in it.tags || it.categoryID == "in.business" || it.categoryID == "in.freelance" }.sumOf { d.base(it) }
    val exp = d.items(s).filter { tag in it.tags }.sumOf { d.base(it) }
    val tax = inc * d.settings.businessTax / 100
    Page(stringResource(R.string.business), Palette.income, onBack) {
        SpendCard(tint = Palette.income) {
            Text(stringResource(R.string.net_month), color = c.secondary)
            BigAmount(inc - exp - tax, base, 38.sp)
            Spacer(Modifier.height(DS.s8))
            Row { listOf(Triple(R.string.incomes, inc, Palette.income), Triple(R.string.expenses, exp, Palette.coral), Triple(R.string.tax, tax, Palette.amber)).forEach { (t, v, col) ->
                Column(Modifier.weight(1f)) { Text(stringResource(t), color = col, style = MaterialTheme.typography.labelSmall); Text(Money.format(v, base, false), fontWeight = FontWeight.Bold) } } }
        }
        SpendCard(padding = 0.dp) {
            SettingRow(Icons.Rounded.Percent, Palette.amber, stringResource(R.string.tax_percent), "${fmtD(d.settings.businessTax)}%") { editTax = true }
            SettingRow(Icons.Rounded.Tag, Palette.blue, stringResource(R.string.ops_tag), tag) { editTag = true }
        }
        Text(stringResource(R.string.business_hint, tag), color = c.tertiary, style = MaterialTheme.typography.bodySmall)
    }
    if (editTax) AmountDialog(stringResource(R.string.tax_percent), d.settings.businessTax) { v -> editTax = false; if (v != null) store.settings { it.copy(businessTax = v.coerceIn(0.0, 100.0)) } }
    if (editTag) NameAmountDialog(stringResource(R.string.ops_tag), null, namePlaceholder = tag) { name, _ ->
        editTag = false
        name?.trim()?.removePrefix("#")?.lowercase()?.takeIf { it.isNotBlank() }?.let { t -> store.settings { it.copy(businessTag = t) } }
    }
}

@Composable
fun AssetsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var adding by remember { mutableStateOf(false) }
    val base = d.settings.baseCurrency
    val total = d.assets.sumOf { d.convert(it.value, it.currency) }
    val invested = d.assets.sumOf { d.convert(it.invested ?: it.value, it.currency) }
    Page(stringResource(R.string.assets), Palette.income, onBack, { AddAction(stringResource(R.string.add)) { adding = true } }) {
        SpendCard(tint = Palette.income) {
            Text(stringResource(R.string.portfolio), color = c.secondary)
            BigAmount(total, base, 38.sp)
            if (invested > 0) Text((if (total >= invested) "+" else "") + Money.format(total - invested, base) + " · " + "%.1f%%".format((total - invested) / invested * 100), color = if (total >= invested) Palette.income else Palette.coral)
            Text(stringResource(R.string.with_accounts, Money.format(total + d.netWorth, base, false)), color = c.secondary, style = MaterialTheme.typography.bodySmall)
        }
        if (d.assets.isEmpty()) SpendCard { EmptyState(Icons.Rounded.ShowChart, stringResource(R.string.assets), stringResource(R.string.assets_sub), Palette.income, stringResource(R.string.add)) { adding = true } }
        d.assets.forEach { a ->
            SpendCard(padding = DS.s12) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(when (a.kind) { AssetKind.deposit -> Icons.Rounded.AccountBalance; AssetKind.stocks -> Icons.Rounded.ShowChart; AssetKind.crypto -> Icons.Rounded.CurrencyBitcoin; AssetKind.property -> Icons.Rounded.House; else -> Icons.Rounded.Savings }, null, tint = Palette.income)
                    Spacer(Modifier.width(DS.s12))
                    Column(Modifier.weight(1f)) { Text(a.name, fontWeight = FontWeight.SemiBold); a.invested?.let { Text(stringResource(R.string.invested, Money.format(it, a.currency, false)), color = c.secondary, style = MaterialTheme.typography.bodySmall) } }
                    Text(Money.format(a.value, a.currency), fontWeight = FontWeight.Bold, style = NumberStyle)
                }
            }
        }
    }
    if (adding) NameAmountDialog(stringResource(R.string.assets), stringResource(R.string.amount)) { name, amount ->
        adding = false
        if (name != null && amount != null) store.change { it.copy(assets = it.assets + Asset(name = name, value = amount, invested = amount, currency = it.settings.baseCurrency)) }
    }
}

// MARK: - Календарь платежей, прогноз, балл

@Composable
fun PaymentsCalendarScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var month by remember { mutableStateOf(LocalDate.now().withDayOfMonth(1)) }
    var sel by remember { mutableStateOf<Int?>(LocalDate.now().dayOfMonth) }
    val byDay = d.paymentsByDay(month)
    val base = d.settings.baseCurrency
    Page(stringResource(R.string.payments_calendar), Palette.coral, onBack) {
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { PeriodPill(Period.month.label(month), { month = month.minusMonths(1) }, { month = month.plusMonths(1) }) }
        SpendCard(padding = DS.s10) {
            val lead = month.dayOfWeek.value - 1
            val days = month.lengthOfMonth()
            Row { java.time.DayOfWeek.entries.forEach { Text(it.getDisplayName(TextStyle.NARROW_STANDALONE, Locale.getDefault()), Modifier.weight(1f), textAlign = TextAlign.Center, color = c.secondary, style = MaterialTheme.typography.labelSmall) } }
            (0 until ((lead + days + 6) / 7)).forEach { w ->
                Row {
                    (0..6).forEach { i ->
                        val day = w * 7 + i - lead + 1
                        Box(Modifier.weight(1f).aspectRatio(1f).padding(2.dp).clip(RoundedCornerShape(10.dp))
                            .background(if (day == sel) c.control else if (byDay[day] != null) Palette.coral.copy(alpha = 0.18f) else Color.Transparent)
                            .clickable(enabled = day in 1..days) { sel = day }, contentAlignment = Alignment.Center) {
                            if (day in 1..days) Text("$day", color = if (day == sel) c.onControl else c.ink, fontWeight = if (byDay[day] != null) FontWeight.Bold else FontWeight.Normal)
                        }
                    }
                }
            }
        }
        Text(stringResource(R.string.planned_month, Money.format(byDay.values.flatten().sumOf { d.convert(it.amount, it.currency) }, base)), color = c.secondary)
        sel?.let { s -> byDay[s]?.let { list -> SpendCard { list.forEach { r -> Row(Modifier.padding(vertical = 4.dp)) { Text(r.name, Modifier.weight(1f), fontWeight = FontWeight.SemiBold); Text(Money.format(r.amount, r.currency), style = NumberStyle) } } } } }
    }
}

@Composable
fun ForecastScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val f = d.forecast()
    val base = d.settings.baseCurrency
    Page(stringResource(R.string.forecast), Palette.indigo, onBack) {
        SpendCard(tint = Palette.indigo) {
            Text(stringResource(R.string.forecast_end), color = c.secondary)
            BigAmount(f.projected, base, 38.sp)
            if (f.usual > 0) {
                val diff = f.projected - f.usual
                StatusPill(stringResource(if (diff > 0) R.string.more_than_usual else R.string.less_than_usual, Money.format(abs(diff), base)), if (diff > 0) Palette.coral else Palette.income)
            }
            Spacer(Modifier.height(DS.s12))
            val now = d.cumulative(d.budgetSpan)
            val today = java.time.temporal.ChronoUnit.DAYS.between(d.budgetSpan.start.toDate(), LocalDate.now()).toInt()
            CumulativeChart(now.take(today + 1), List(now.size) { i -> f.projected * (i + 1) / now.size }, now.size, Palette.indigo, Modifier.fillMaxWidth().height(150.dp))
        }
        SpendCard {
            DetailRow(stringResource(R.string.spent), Money.format(f.spentSoFar, base))
            DetailRow(stringResource(R.string.upcoming_payments), Money.format(f.upcoming, base))
            DetailRow(stringResource(R.string.usual_month), if (f.usual > 0) Money.format(f.usual, base) else "—")
        }
    }
}

@Composable
fun ScoreScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val score = d.score() * 10
    val s = d.budgetSpan
    val inc = d.earned(s); val sp = d.spent(s)
    val tint = if (score >= 70) Palette.income else if (score >= 40) Palette.amber else Palette.coral
    Page(stringResource(R.string.your_score), tint, onBack) {
        Box(Modifier.fillMaxWidth().padding(vertical = DS.s16), contentAlignment = Alignment.Center) {
            ProgressRing(score / 100.0, Modifier.size(200.dp), 16.dp, tint)
            Column(horizontalAlignment = Alignment.CenterHorizontally) { Text("$score", fontSize = 56.sp, fontWeight = FontWeight.Bold); Text(stringResource(R.string.of_100), color = c.secondary) }
        }
        SpendCard {
            val parts = listOf(
                Triple(R.string.score_saving, if (inc > 0) ((inc - sp) / inc).coerceIn(0.0, 1.0) else 0.0, if (inc > 0) "${((inc - sp) / inc * 100).roundToInt()}%" else "—"),
                Triple(R.string.score_budget, if (d.pace == Pace.calm) 1.0 else if (d.pace == Pace.ahead) 0.5 else 0.0, stringResource(when (d.pace) { Pace.calm -> R.string.pace_calm; Pace.ahead -> R.string.pace_ahead; Pace.over -> R.string.pace_over })),
                Triple(R.string.score_cushion, (d.netWorth / sp.coerceAtLeast(1.0) / 6).coerceIn(0.0, 1.0), stringResource(R.string.months_n, (d.netWorth / sp.coerceAtLeast(1.0)).toInt())),
            )
            parts.forEach { (t, p, v) ->
                Column(Modifier.padding(vertical = 6.dp)) {
                    Row { Text(stringResource(t), Modifier.weight(1f), fontWeight = FontWeight.SemiBold); Text(v, color = c.secondary) }
                    Spacer(Modifier.height(4.dp)); Bar(p, tint)
                }
            }
        }
    }
}

// MARK: - Валюта, оформление, импорт, справочник

@Composable
fun CurrencyScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var amount by remember { mutableStateOf("100") }
    var from by remember { mutableStateOf(d.settings.baseCurrency) }
    var to by remember { mutableStateOf(if (d.settings.baseCurrency == "EUR") "USD" else "EUR") }
    val v = AmountParser.parse(amount) ?: 0.0
    Page(stringResource(R.string.currency), Palette.cyan, onBack) {
        SpendCard(tint = Palette.cyan) {
            OutlinedTextField(amount, { amount = it }, Modifier.fillMaxWidth(), singleLine = true, textStyle = MaterialTheme.typography.headlineSmall, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal))
            Spacer(Modifier.height(DS.s8))
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s6)) { d.rates.keys.sorted().forEach { k -> Chip(k, k == from) { from = k } } }
            Icon(Icons.Rounded.SwapVert, null, tint = c.secondary, modifier = Modifier.padding(vertical = 6.dp).clickable { val t = from; from = to; to = t })
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s6)) { d.rates.keys.sorted().forEach { k -> Chip(k, k == to) { to = k } } }
            Spacer(Modifier.height(DS.s12))
            Text(Money.format(d.convert(v, from, to), to), fontSize = 34.sp, fontWeight = FontWeight.Bold)
            Text("1 $from = ${"%.4f".format(d.convert(1.0, from, to))} $to", color = c.secondary)
        }
        val scope = rememberCoroutineScope()
        var loading by remember { mutableStateOf(false) }
        Text(d.ratesUpdated?.let { stringResource(R.string.rates_updated, it.dateLabel()) } ?: stringResource(R.string.rates_note), color = c.tertiary, style = MaterialTheme.typography.bodySmall)
        SecondaryButton(stringResource(if (loading) R.string.loading else R.string.refresh), Modifier.fillMaxWidth()) {
            if (!loading) { loading = true; scope.launch { FXService.refresh(store, force = true); loading = false } }
        }
    }
}

@Composable
fun AppearanceScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val accents = listOf(0xFFB27AL, 0xF472B6L, 0xA78BFAL, 0x60A5FAL, 0x22D3EEL, 0x34D399L, 0xA3E635L, 0xFBBF24L)
    Page(stringResource(R.string.appearance), Palette.coral, onBack) {
        SpendCard {
            CardHeader(Icons.Rounded.Palette, stringResource(R.string.accent), Palette.coral)
            Row(horizontalArrangement = Arrangement.spacedBy(DS.s10)) {
                accents.forEach { a -> Box(Modifier.size(34.dp).clip(CircleShape).background(Palette.hex(a)).clickable { store.settings { it.copy(accentHex = a) } }, contentAlignment = Alignment.Center) {
                    if (d.settings.accentHex == a) Icon(Icons.Rounded.Check, null, tint = Color.White) } }
            }
        }
        SpendCard {
            CardHeader(Icons.Rounded.DarkMode, stringResource(R.string.theme), Palette.indigo)
            Segments(d.settings.theme, listOf(0 to stringResource(R.string.theme_system), 1 to stringResource(R.string.theme_dark), 2 to stringResource(R.string.theme_light)), { t -> store.settings { it.copy(theme = t) } })
        }
    }
}

@Composable
fun ImportScreen(store: SpendStore, onBack: () -> Unit) {
    val ctx = LocalContext.current
    val c = LocalSpend.current
    var info by remember { mutableStateOf<String?>(null) }
    val done = stringResource(R.string.imported_n)
    val pick = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        uri ?: return@rememberLauncherForActivityResult
        val text = ctx.contentResolver.openInputStream(uri)?.bufferedReader()?.readText() ?: return@rememberLauncherForActivityResult
        val added = Csv.import(text, store.value)
        store.change { it.copy(txns = it.txns + added) }
        info = done.replace("%d", "${added.size}")
    }
    Page(stringResource(R.string.import_csv), Palette.lime, onBack) {
        Text(stringResource(R.string.import_sub), color = c.secondary)
        PrimaryButton(stringResource(R.string.choose_file), Modifier.fillMaxWidth()) { pick.launch("text/*") }
        info?.let { SpendCard(tint = Palette.income) { Text(it, fontWeight = FontWeight.SemiBold) } }
    }
}

@Composable
fun HelpScreen(onBack: () -> Unit) {
    val c = LocalSpend.current
    val qa = listOf(R.string.help_q1 to R.string.help_a1, R.string.help_q2 to R.string.help_a2, R.string.help_q3 to R.string.help_a3, R.string.help_q4 to R.string.help_a4, R.string.help_q5 to R.string.help_a5)
    var open by remember { mutableStateOf<Int?>(null) }
    Page(stringResource(R.string.help), Palette.blue, onBack) {
        qa.forEachIndexed { i, (q, a) ->
            SpendCard(onClick = { open = if (open == i) null else i }) {
                Row(verticalAlignment = Alignment.CenterVertically) { Text(stringResource(q), Modifier.weight(1f), fontWeight = FontWeight.SemiBold); Icon(if (open == i) Icons.Rounded.ExpandLess else Icons.Rounded.ExpandMore, null, tint = c.tertiary) }
                if (open == i) Text(stringResource(a), color = c.secondary, modifier = Modifier.padding(top = DS.s8))
            }
        }
    }
}
