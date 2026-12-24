package com.gluckcheeest.spend.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import kotlin.math.abs
import kotlin.math.roundToInt

internal fun Long.dateLabel(): String = toDate().format(DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM))

@Composable
internal fun Page(title: String, tint: Color, onBack: () -> Unit, action: (@Composable RowScope.() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxSize().backdrop(tint).verticalScroll(rememberScrollState()).padding(bottom = 60.dp)) {
        PageTop(title, onBack) { action?.invoke(this) }
        Column(Modifier.padding(horizontal = DS.s16), verticalArrangement = Arrangement.spacedBy(DS.s12), content = content)
    }
}

@Composable
internal fun AddAction(label: String, onClick: () -> Unit) {
    val c = LocalSpend.current
    Box(Modifier.size(44.dp).clip(CircleShape).background(c.card.copy(alpha = if (c.dark) 0.6f else 0.85f)).clickable(onClick = onClick), contentAlignment = Alignment.Center) {
        Icon(Icons.Rounded.Add, label, tint = c.ink)
    }
}

// MARK: - Счета

@Composable
fun AccountsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var adding by remember { mutableStateOf(false) }
    Page(stringResource(R.string.accounts), Palette.blue, onBack, { AddAction(stringResource(R.string.add_account)) { adding = true } }) {
        SpendCard(tint = Palette.blue) {
            Text(stringResource(R.string.net_worth), color = c.secondary)
            BigAmount(d.netWorth, d.settings.baseCurrency, 38.sp)
        }
        d.accounts.filter { !it.archived }.forEach { a ->
            val bal = d.balance(a)
            SpendCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(44.dp).clip(RoundedCornerShape(14.dp)).background(Palette.hex(a.colorHex)), contentAlignment = Alignment.Center) {
                        Icon(icon(accountIcon(a.kind)), null, tint = Color.White)
                    }
                    Spacer(Modifier.width(DS.s12))
                    Column(Modifier.weight(1f)) {
                        Text(a.name, fontWeight = FontWeight.SemiBold)
                        val month = d.items(d.budgetSpan).filter { it.accountID == a.id }
                        Text(stringResource(R.string.n_ops_month, month.size), color = c.secondary, style = MaterialTheme.typography.bodySmall)
                    }
                    Text(Money.format(bal, a.currency), fontWeight = FontWeight.Bold, style = NumberStyle, color = if (bal < 0) Palette.coral else c.ink)
                }
            }
        }
    }
    if (adding) NameAmountDialog(stringResource(R.string.add_account), stringResource(R.string.balance)) { name, amount ->
        adding = false
        if (name != null) store.change { it.copy(accounts = it.accounts + Account(name = name, currency = it.settings.baseCurrency, initialBalance = amount ?: 0.0,
            colorHex = listOf(0x60A5FAL, 0x34D399L, 0xA78BFAL, 0xF472B6L, 0x22D3EEL).random())) }
    }
}

// MARK: - Подписки и платежи

@Composable
fun SubscriptionsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val base = d.settings.baseCurrency
    var adding by remember { mutableStateOf(false) }
    val tint = Palette.indigo
    Page(stringResource(R.string.subscriptions), tint, onBack, { AddAction(stringResource(R.string.add_subscription)) { adding = true } }) {
        SpendCard(tint = tint) {
            Text(stringResource(R.string.per_month), color = c.secondary)
            BigAmount(d.monthlySubscriptions, base, 38.sp)
            Text(stringResource(R.string.per_year_about, Money.format(d.monthlySubscriptions * 12, base, false)), color = c.tertiary, style = MaterialTheme.typography.bodySmall)
        }
        if (d.recurring.isEmpty()) SpendCard { EmptyState(Icons.Rounded.Autorenew, stringResource(R.string.no_subs_title), stringResource(R.string.no_subs_sub), tint, stringResource(R.string.add_subscription)) { adding = true } }
        d.recurring.sortedBy { it.nextDate }.forEach { r ->
            val days = ((r.nextDate - System.currentTimeMillis()) / 86_400_000L).toInt()
            SpendCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(42.dp).clip(CircleShape).background(Palette.hex(r.colorHex)), contentAlignment = Alignment.Center) {
                        Text(r.name.take(1).uppercase(), color = Color.White, fontWeight = FontWeight.Bold)
                    }
                    Spacer(Modifier.width(DS.s12))
                    Column(Modifier.weight(1f)) {
                        Text(r.name, fontWeight = FontWeight.SemiBold)
                        Text(if (days <= 0) stringResource(R.string.today) else stringResource(R.string.in_days, days), color = if (days <= 3) Palette.amber else c.secondary, style = MaterialTheme.typography.bodySmall)
                    }
                    Text((if (r.variable) "~" else "") + Money.format(r.amount, r.currency), fontWeight = FontWeight.Bold, style = NumberStyle)
                }
            }
        }
    }
    if (adding) NameAmountDialog(stringResource(R.string.add_subscription), stringResource(R.string.amount)) { name, amount ->
        adding = false
        if (name != null && amount != null) store.change { it.copy(recurring = it.recurring + RecurringPayment(name = name, amount = amount, currency = it.settings.baseCurrency,
            nextDate = LocalDate.now().plusMonths(1).startMillis())) }
    }
}

// MARK: - Цели

@Composable
fun GoalsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var adding by remember { mutableStateOf(false) }
    var topUp by remember { mutableStateOf<Goal?>(null) }
    val tint = Palette.coral
    Page(stringResource(R.string.goals), tint, onBack, { AddAction(stringResource(R.string.add_goal)) { adding = true } }) {
        SpendCard(tint = tint) {
            Text(stringResource(R.string.saved_for_goals), color = c.secondary)
            BigAmount(d.goals.sumOf { d.convert(it.saved, it.currency) }, d.settings.baseCurrency, 38.sp)
        }
        if (d.goals.isEmpty()) SpendCard { EmptyState(Icons.Rounded.TrackChanges, stringResource(R.string.no_goals_title), stringResource(R.string.no_goals_sub), tint, stringResource(R.string.add_goal)) { adding = true } }
        d.goals.forEach { g ->
            val p = if (g.target > 0) g.saved / g.target else 0.0
            val color = Palette.hex(g.colorHex)
            SpendCard(tint = color, onClick = { topUp = g }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(64.dp), contentAlignment = Alignment.Center) {
                        ProgressRing(p, Modifier.fillMaxSize(), 7.dp, color)
                        Icon(icon(g.icon), null, tint = color)
                    }
                    Spacer(Modifier.width(DS.s14))
                    Column(Modifier.weight(1f)) {
                        Text(g.name, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleMedium)
                        Text("${Money.format(g.saved, g.currency, false)} / ${Money.format(g.target, g.currency, false)}", color = c.secondary, style = NumberStyle)
                        Text("${(p * 100).roundToInt()}%", color = color, fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
    }
    if (adding) NameAmountDialog(stringResource(R.string.add_goal), stringResource(R.string.goal_target)) { name, amount ->
        adding = false
        if (name != null && amount != null) store.change { it.copy(goals = it.goals + Goal(name = name, target = amount, currency = it.settings.baseCurrency)) }
    }
    topUp?.let { g ->
        AmountDialog(stringResource(R.string.top_up_goal, g.name), null) { v ->
            topUp = null
            if (v != null && v > 0) store.change { d2 -> d2.copy(goals = d2.goals.map { if (it.id == g.id) it.copy(saved = it.saved + v) else it }) }
        }
    }
}

// MARK: - Долги

@Composable
fun DebtsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val base = d.settings.baseCurrency
    var adding by remember { mutableStateOf<Boolean?>(null) }
    val nets = d.debtNets()
    Page(stringResource(R.string.debts), Palette.coral, onBack) {
        val owedToMe = nets.filter { it.second > 0 }.sumOf { it.second }
        val iOwe = -nets.filter { it.second < 0 }.sumOf { it.second }
        Row(horizontalArrangement = Arrangement.spacedBy(DS.s12)) {
            SpendCard(Modifier.weight(1f), tint = Palette.income) {
                Text(stringResource(R.string.owed_to_me), color = Palette.income, fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.labelLarge)
                Text(Money.format(owedToMe, base), fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleLarge.merge(NumberStyle))
            }
            SpendCard(Modifier.weight(1f), tint = Palette.coral) {
                Text(stringResource(R.string.i_owe), color = Palette.coral, fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.labelLarge)
                Text(Money.format(iOwe, base), fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleLarge.merge(NumberStyle))
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(DS.s8)) {
            SecondaryButton(stringResource(R.string.they_owe_me), Modifier.weight(1f)) { adding = false }
            SecondaryButton(stringResource(R.string.i_owe_them), Modifier.weight(1f)) { adding = true }
        }
        if (nets.isEmpty()) SpendCard { EmptyState(Icons.Rounded.Handshake, stringResource(R.string.no_debts_title), stringResource(R.string.no_debts_sub), Palette.coral) }
        nets.forEach { (person, net) ->
            SpendCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(42.dp).clip(CircleShape).background(c.raised), contentAlignment = Alignment.Center) { Text(person.take(1).uppercase(), fontWeight = FontWeight.Bold) }
                    Spacer(Modifier.width(DS.s12))
                    Column(Modifier.weight(1f)) {
                        Text(person, fontWeight = FontWeight.SemiBold)
                        Text(stringResource(if (net > 0) R.string.owes_you else R.string.you_owe), color = c.secondary, style = MaterialTheme.typography.bodySmall)
                    }
                    Text(Money.format(abs(net), base), fontWeight = FontWeight.Bold, color = if (net > 0) Palette.income else Palette.coral, style = NumberStyle)
                    IconButton(onClick = {
                        val before = store.value
                        store.change { d2 -> d2.copy(debts = d2.debts.map { if (it.person.trim().equals(person.trim(), true)) it.copy(settled = true) else it }) }
                        store.show(person, before)
                    }) { Icon(Icons.Rounded.CheckCircle, stringResource(R.string.settle), tint = c.tertiary) }
                }
            }
        }
    }
    adding?.let { iOwe ->
        NameAmountDialog(stringResource(if (iOwe) R.string.i_owe_them else R.string.they_owe_me), stringResource(R.string.amount), namePlaceholder = stringResource(R.string.who)) { name, amount ->
            adding = null
            if (name != null && amount != null) store.change { it.copy(debts = it.debts + Debt(person = name, iOwe = iOwe, amount = amount, currency = it.settings.baseCurrency)) }
        }
    }
}

// MARK: - Питомцы

@Composable
fun PetsScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val base = d.settings.baseCurrency
    val tint = Palette.coral
    var adding by remember { mutableStateOf(false) }
    val span = d.budgetSpan
    val petTx = d.items(span).filter { it.categoryID == "pets" || d.category(it.categoryID)?.parentID == "pets" }
    fun share(t: Txn, id: String?): Double {
        val ids = t.petIDs
        val v = d.base(t)
        return if (id == null) (if (ids.isEmpty()) v else 0.0) else if (id in ids) v / ids.size else 0.0
    }
    val total = petTx.sumOf { d.base(it) }
    Page(stringResource(R.string.my_pets), tint, onBack, { AddAction(stringResource(R.string.add_pet)) { adding = true } }) {
        SpendCard(tint = tint) {
            CardHeader(Icons.Rounded.Pets, stringResource(R.string.this_month), tint)
            BigAmount(total, base, 38.sp)
        }
        if (d.pets.none { !it.archived }) SpendCard { EmptyState(Icons.Rounded.Pets, stringResource(R.string.my_pets), stringResource(R.string.pets_empty_sub), tint, stringResource(R.string.add_pet)) { adding = true } }
        d.pets.filter { !it.archived }.forEach { p ->
            val v = petTx.sumOf { share(it, p.id) }
            SpendCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(46.dp).clip(CircleShape).background(Palette.hex(p.colorHex ?: 0xD6A36A).copy(alpha = 0.25f)), contentAlignment = Alignment.Center) { Text(p.face, fontSize = 24.sp) }
                    Spacer(Modifier.width(DS.s12))
                    Column(Modifier.weight(1f)) {
                        Text(p.name, fontWeight = FontWeight.SemiBold)
                        Text(stringResource(species(p.species)), color = c.secondary, style = MaterialTheme.typography.bodySmall)
                    }
                    Text(Money.format(v, base), fontWeight = FontWeight.Bold, style = NumberStyle)
                }
            }
        }
    }
    if (adding) NameAmountDialog(stringResource(R.string.add_pet), null, namePlaceholder = stringResource(R.string.pet_name)) { name, _ ->
        adding = false
        if (name != null) store.change { it.copy(pets = it.pets + Pet(name = name)) }
    }
}

fun species(s: PetSpecies) = when (s) {
    PetSpecies.dog -> R.string.species_dog; PetSpecies.cat -> R.string.species_cat; PetSpecies.bird -> R.string.species_bird
    PetSpecies.rodent -> R.string.species_rodent; PetSpecies.fish -> R.string.species_fish; PetSpecies.reptile -> R.string.species_reptile; PetSpecies.other -> R.string.species_other
}

// MARK: - Категории

@Composable
fun CategoriesScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var kind by remember { mutableStateOf(TxKind.expense) }
    Page(stringResource(R.string.categories), Palette.sky, onBack) {
        Segments(kind, listOf(TxKind.expense to stringResource(R.string.expenses), TxKind.income to stringResource(R.string.incomes)), { kind = it })
        d.categories.filter { it.kind == kind && it.parentID == null }.sortedBy { it.order }.forEach { cat ->
            SpendCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    CategoryIcon(cat)
                    Spacer(Modifier.width(DS.s12))
                    Column(Modifier.weight(1f)) {
                        Text(cat.name, fontWeight = FontWeight.SemiBold)
                        val subs = d.categories.filter { it.parentID == cat.id }
                        if (subs.isNotEmpty()) Text(subs.joinToString(", ") { it.name }, color = c.secondary, style = MaterialTheme.typography.bodySmall, maxLines = 2)
                    }
                    Switch(!cat.hidden, { on -> store.change { d2 -> d2.copy(categories = d2.categories.map { if (it.id == cat.id) it.copy(hidden = !on) else it }) } },
                        colors = SwitchDefaults.colors(checkedTrackColor = c.control, checkedThumbColor = c.onControl))
                }
            }
        }
    }
}

// MARK: - Разделить счёт

@Composable
fun SplitScreen(store: SpendStore, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val base = d.settings.baseCurrency
    var total by remember { mutableStateOf("84") }
    val me = stringResource(R.string.me)
    val other = stringResource(R.string.demo_family_name)
    var people by remember { mutableStateOf(listOf(PersonPaid(me, "84"), PersonPaid(other, "0"), PersonPaid("Max", "0"))) }
    var newName by remember { mutableStateOf("") }
    val sum = AmountParser.parse(total) ?: 0.0
    val share = if (people.isNotEmpty()) sum / people.size else 0.0
    val moves = FairShare.settle(people.map { it.name to ((AmountParser.parse(it.paid) ?: 0.0) - share) })
    Page(stringResource(R.string.split_bill), Palette.violet, onBack) {
        SpendCard(tint = Palette.violet) {
            Text(stringResource(R.string.total), color = c.secondary)
            OutlinedTextField(total, { total = it }, singleLine = true, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal), textStyle = MaterialTheme.typography.headlineMedium)
            Spacer(Modifier.height(DS.s8))
            Text(stringResource(R.string.each_share, Money.format(share, base)), fontWeight = FontWeight.SemiBold)
        }
        SpendCard {
            CardHeader(Icons.Rounded.Groups, stringResource(R.string.who_paid), Palette.violet)
            people.forEachIndexed { i, p ->
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(vertical = 4.dp)) {
                    Text(p.name, modifier = Modifier.weight(1f), fontWeight = FontWeight.SemiBold)
                    OutlinedTextField(p.paid, { v -> people = people.toMutableList().also { it[i] = p.copy(paid = v) } }, Modifier.width(120.dp), singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal))
                    if (people.size > 2) IconButton(onClick = { people = people - p }) { Icon(Icons.Rounded.Close, stringResource(R.string.remove), tint = c.tertiary) }
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                OutlinedTextField(newName, { newName = it }, Modifier.weight(1f), singleLine = true, placeholder = { Text(stringResource(R.string.name_placeholder)) })
                IconButton(onClick = { if (newName.isNotBlank()) { people = people + PersonPaid(newName.trim(), "0"); newName = "" } }) { Icon(Icons.Rounded.PersonAdd, stringResource(R.string.add)) }
            }
        }
        if (moves.isNotEmpty()) SpendCard(tint = Palette.income) {
            CardHeader(Icons.Rounded.SwapHoriz, stringResource(R.string.who_pays_whom), Palette.income)
            moves.forEach { m ->
                Row(Modifier.padding(vertical = 4.dp)) {
                    Text("${m.from} → ${m.to}", modifier = Modifier.weight(1f))
                    Text(Money.format(m.amount, base), fontWeight = FontWeight.Bold, style = NumberStyle)
                }
            }
        }
    }
}

data class PersonPaid(val name: String, val paid: String)

// MARK: - Подробности операции

@Composable
fun TxnDetail(store: SpendStore, id: String, onBack: () -> Unit) {
    val d by store.data.collectAsState()
    val t = d.txns.firstOrNull { it.id == id } ?: run { LaunchedEffect(Unit) { onBack() }; return }
    val c = LocalSpend.current
    val cat = d.category(t.categoryID)
    var editing by remember { mutableStateOf(false) }
    val deleted = stringResource(R.string.deleted)
    if (editing) {
        Column(Modifier.fillMaxSize().background(c.bg).statusBarsPadding()) {
            PageTop(stringResource(R.string.edit), { editing = false })
            EntryContent(store, t) { editing = false }
        }
        return
    }
    Page(stringResource(R.string.operation), Palette.hex(cat?.colorHex ?: 0x60A5FA), onBack) {
        Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
            CategoryIcon(cat, 72.dp)
            Spacer(Modifier.height(DS.s12))
            Text(t.title.ifBlank { cat?.name ?: "" }, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
            BigAmount(if (t.kind == TxKind.expense) -t.amount else t.amount, t.currency, 40.sp, color = if (t.kind == TxKind.income) Palette.income else c.ink)
            Text(java.time.Instant.ofEpochMilli(t.date).atZone(zone).format(DateTimeFormatter.ofLocalizedDateTime(FormatStyle.MEDIUM, FormatStyle.SHORT)), color = c.secondary)
        }
        SpendCard {
            DetailRow(stringResource(R.string.category), cat?.name ?: "—")
            DetailRow(stringResource(R.string.account), d.account(t.accountID)?.name ?: "—")
            if (t.petIDs.isNotEmpty()) DetailRow(stringResource(R.string.for_whom), d.pets.filter { it.id in t.petIDs }.joinToString { it.face + " " + it.name })
            if (t.currency != d.settings.baseCurrency) DetailRow(stringResource(R.string.in_base), Money.format(d.base(t), d.settings.baseCurrency))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(DS.s10)) {
            SecondaryButton(stringResource(R.string.edit), Modifier.weight(1f)) { editing = true }
            Button({ store.delete(t, deleted); onBack() }, Modifier.weight(1f).heightIn(min = 48.dp), shape = CircleShape,
                colors = ButtonDefaults.buttonColors(containerColor = Palette.coral.copy(alpha = 0.15f), contentColor = Palette.coral)) {
                Text(stringResource(R.string.delete), fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
internal fun DetailRow(title: String, value: String) {
    Row(Modifier.fillMaxWidth().padding(vertical = 8.dp)) {
        Text(title, color = LocalSpend.current.secondary, modifier = Modifier.weight(1f))
        Text(value, fontWeight = FontWeight.SemiBold)
    }
}

// MARK: - Диалог «название + сумма»

@Composable
fun NameAmountDialog(title: String, amountLabel: String?, namePlaceholder: String? = null, onResult: (String?, Double?) -> Unit) {
    var name by remember { mutableStateOf("") }
    var amount by remember { mutableStateOf("") }
    AlertDialog(
        onDismissRequest = { onResult(null, null) },
        title = { Text(title) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(DS.s10)) {
                OutlinedTextField(name, { name = it }, singleLine = true, placeholder = { Text(namePlaceholder ?: stringResource(R.string.name)) })
                amountLabel?.let { OutlinedTextField(amount, { amount = it }, singleLine = true, label = { Text(it) }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal)) }
            }
        },
        confirmButton = {
            TextButton(onClick = { onResult(name.trim().ifBlank { null }, AmountParser.parse(amount)) }, enabled = name.isNotBlank() && (amountLabel == null || AmountParser.parse(amount) != null)) {
                Text(stringResource(R.string.save))
            }
        },
        dismissButton = { TextButton(onClick = { onResult(null, null) }) { Text(stringResource(R.string.cancel)) } },
    )
}
