package com.gluckcheeest.spend.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Backspace
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*

/** Ввод операции: сумма с калькулятором, категория в один тап, счёт, заметка, «Для кого» у питомцев. */
@Composable
fun EntryContent(store: SpendStore, editing: Txn? = null, initialKind: TxKind = TxKind.expense, onDone: () -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val haptic = LocalHapticFeedback.current
    var kind by remember { mutableStateOf(editing?.kind ?: initialKind) }
    var expr by remember { mutableStateOf(editing?.amount?.let { if (it % 1.0 == 0.0) it.toLong().toString() else it.toString() } ?: "0") }
    var categoryID by remember { mutableStateOf(editing?.categoryID) }
    var accountID by remember { mutableStateOf(editing?.accountID ?: d.defaultAccount?.id) }
    var toAccountID by remember { mutableStateOf(editing?.toAccountID ?: d.accounts.firstOrNull { it.id != d.defaultAccount?.id }?.id) }
    var note by remember { mutableStateOf(editing?.title ?: "") }
    var pets by remember { mutableStateOf(editing?.petIDs ?: emptyList()) }
    var phraseMode by remember { mutableStateOf(false) }
    var phrase by remember { mutableStateOf("") }
    val recordedText = androidx.compose.ui.res.stringResource(R.string.phrase_recorded, 0).substringBefore("0")
    val amount = Calc.evaluate(expr.replace(',', '.')) ?: 0.0
    val account = d.account(accountID)
    val currency = account?.currency ?: d.settings.baseCurrency
    val tint = when (kind) { TxKind.expense -> Palette.indigo; TxKind.income -> Palette.income; TxKind.transfer -> Palette.sky }

    fun press(k: String) {
        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        expr = when (k) {
            "⌫" -> expr.dropLast(1).ifEmpty { "0" }
            "C" -> "0"
            "+", "−", "×", "÷" -> if (expr.last() in "+−×÷") expr.dropLast(1) + k else expr + k
            "," -> { val tail = expr.split('+', '−', '×', '÷').last(); if (tail.contains(',')) expr else "$expr," }
            else -> {
                val tail = expr.split('+', '−', '×', '÷').last()
                if (tail.contains(',') && tail.substringAfter(',').length >= 2) expr
                else if (expr == "0") k else expr + k
            }
        }
    }

    fun save() {
        if (amount <= 0) return
        val cat = when (kind) {
            TxKind.transfer -> null
            else -> categoryID ?: Keywords.category(note) ?: if (kind == TxKind.income) "in.other" else "other"
        }
        val t = (editing ?: Txn(amount = amount, currency = currency)).copy(
            kind = kind, amount = amount, currency = currency, accountID = accountID,
            toAccountID = if (kind == TxKind.transfer) toAccountID else null,
            categoryID = cat, merchant = note.trim(), note = "",
            petIDs = if (cat != null && d.category(cat)?.let { it.id == "pets" || it.parentID == "pets" } == true) pets else emptyList(),
        )
        if (editing != null) store.update(t) else store.add(t)
        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
        onDone()
    }

    Column(Modifier.fillMaxWidth().background(c.bg).sectionGlow(tint, c.dark, Palette.indigo).navigationBarsPadding().padding(horizontal = DS.s16)) {
        Spacer(Modifier.height(DS.s8))
        Segments(kind, listOf(TxKind.expense to stringResource(R.string.expense), TxKind.income to stringResource(R.string.income), TxKind.transfer to stringResource(R.string.transfer)),
            { kind = it; categoryID = null })

        // Сумма
        Box(Modifier.fillMaxWidth().padding(vertical = DS.s16), contentAlignment = Alignment.Center) {
            Row(verticalAlignment = Alignment.Bottom, modifier = Modifier.semantics(mergeDescendants = true) { contentDescription = Money.format(amount, currency) }) {
                Text(expr, fontSize = 52.sp, fontWeight = FontWeight.Bold, style = NumberStyle, color = if (amount == 0.0) c.tertiary else c.ink, maxLines = 1)
                Text(" " + Money.symbol(currency), fontSize = 26.sp, fontWeight = FontWeight.SemiBold, color = c.tertiary, modifier = Modifier.padding(bottom = 8.dp))
            }
        }
        if (expr.any { it in "+−×÷" } && amount > 0) Text("= " + Money.format(amount, currency), color = c.secondary, modifier = Modifier.align(Alignment.CenterHorizontally))

        // Счета
        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s8)) {
            d.accounts.filter { !it.archived }.forEach { a ->
                Chip(a.name, a.id == accountID, icon(accountIcon(a.kind))) { accountID = a.id }
            }
        }
        if (kind == TxKind.transfer) {
            Spacer(Modifier.height(DS.s8))
            Text(stringResource(R.string.to_account), style = MaterialTheme.typography.labelLarge, color = c.secondary)
            Spacer(Modifier.height(DS.s6))
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s8)) {
                d.accounts.filter { !it.archived && it.id != accountID }.forEach { a -> Chip(a.name, a.id == toAccountID, icon(accountIcon(a.kind))) { toAccountID = a.id } }
            }
        }

        // Категории
        if (kind != TxKind.transfer) {
            Spacer(Modifier.height(DS.s12))
            val cats = d.categories.filter { it.kind == kind && it.parentID == null && !it.hidden }.sortedBy { it.order }
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s10)) {
                cats.forEach { cat ->
                    val on = categoryID == cat.id || d.category(categoryID)?.parentID == cat.id
                    Column(
                        Modifier.width(64.dp).clip(RoundedCornerShape(16.dp)).clickable(role = Role.RadioButton) { categoryID = cat.id }
                            .then(if (on) Modifier.border(2.dp, Palette.hex(cat.colorHex), RoundedCornerShape(16.dp)) else Modifier).padding(vertical = 6.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        CategoryIcon(cat, 44.dp)
                        Text(cat.name, style = MaterialTheme.typography.labelSmall, maxLines = 2, minLines = 2, lineHeight = 13.sp,
                            textAlign = androidx.compose.ui.text.style.TextAlign.Center, color = if (on) c.ink else c.secondary)
                    }
                }
            }
            val top = d.topCategory(categoryID)
            val subs = top?.let { t -> d.categories.filter { it.parentID == t.id && !it.hidden }.sortedBy { it.order } } ?: emptyList()
            if (subs.isNotEmpty()) {
                Spacer(Modifier.height(DS.s8))
                Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s8)) {
                    subs.forEach { s -> Chip(s.name, categoryID == s.id, icon(s.icon)) { categoryID = if (categoryID == s.id) (top?.id ?: s.id) else s.id } }
                }
            }
            if (top?.id == "pets" && d.pets.any { !it.archived }) {
                Spacer(Modifier.height(DS.s8))
                Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(DS.s8), verticalAlignment = Alignment.CenterVertically) {
                    Text(stringResource(R.string.for_whom), style = MaterialTheme.typography.labelLarge, color = c.secondary)
                    Chip("🐾 " + stringResource(R.string.pets_common), pets.isEmpty()) { pets = emptyList() }
                    d.pets.filter { !it.archived }.forEach { p ->
                        Chip(p.face + " " + p.name, p.id in pets) { pets = if (p.id in pets) pets - p.id else pets + p.id }
                    }
                }
            }
        }

        Spacer(Modifier.height(DS.s10))
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (phraseMode) {
                // Фразой: «кофе 4,50 и такси 12» — несколько трат за раз.
                OutlinedTextField(phrase, { phrase = it }, Modifier.weight(1f), singleLine = true,
                    placeholder = { Text(stringResource(R.string.phrase_hint)) }, shape = RoundedCornerShape(16.dp),
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Send),
                    colors = OutlinedTextFieldDefaults.colors(unfocusedContainerColor = c.card, focusedContainerColor = c.card, unfocusedBorderColor = Color0, focusedBorderColor = c.line),
                    trailingIcon = {
                        IconButton(onClick = {
                            val items = PhraseParser.parse(phrase)
                            if (items.isNotEmpty()) {
                                items.forEach { i ->
                                    store.add(Txn(amount = i.amount, currency = i.currency ?: currency, accountID = accountID,
                                        categoryID = Keywords.category(i.text) ?: "other", merchant = i.text.replaceFirstChar { it.titlecase() }))
                                }
                                store.show(recordedText + items.size)
                                onDone()
                            }
                        }) { Icon(Icons.Rounded.Send, stringResource(R.string.record)) }
                    })
            } else {
                OutlinedTextField(note, { note = it }, Modifier.weight(1f), singleLine = true,
                    placeholder = { Text(stringResource(R.string.note_placeholder)) }, shape = RoundedCornerShape(16.dp),
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                    colors = OutlinedTextFieldDefaults.colors(unfocusedContainerColor = c.card, focusedContainerColor = c.card, unfocusedBorderColor = Color0, focusedBorderColor = c.line))
            }
            if (editing == null && kind == TxKind.expense) {
                Spacer(Modifier.width(DS.s8))
                Chip(stringResource(R.string.phrase), phraseMode, Icons.Rounded.ChatBubble) { phraseMode = !phraseMode }
            }
        }

        // Клавиатура
        Spacer(Modifier.height(DS.s10))
        val keys = listOf(listOf("7", "8", "9", "⌫"), listOf("4", "5", "6", "C"), listOf("1", "2", "3", "+"), listOf(",", "0", "−", "×"))
        keys.forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(DS.s8), modifier = Modifier.padding(bottom = DS.s8)) {
                row.forEach { k ->
                    Box(
                        Modifier.weight(1f).height(54.dp).clip(RoundedCornerShape(16.dp)).background(c.card).clickable(role = Role.Button) { press(k) }
                            .semantics { contentDescription = when (k) { "⌫" -> "Backspace"; "C" -> "Clear"; else -> k } },
                        contentAlignment = Alignment.Center,
                    ) {
                        if (k == "⌫") Icon(Icons.AutoMirrored.Rounded.Backspace, null, tint = c.ink)
                        else Text(k, fontSize = 24.sp, fontWeight = FontWeight.Medium, color = if (k == "C") Palette.amber else c.ink)
                    }
                }
            }
        }
        PrimaryButton(stringResource(if (editing != null) R.string.save else R.string.record), Modifier.fillMaxWidth(), enabled = amount > 0) { save() }
        Spacer(Modifier.height(DS.s12))
    }
}

private val Color0 = androidx.compose.ui.graphics.Color.Transparent
