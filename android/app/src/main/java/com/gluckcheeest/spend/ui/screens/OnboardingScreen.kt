package com.gluckcheeest.spend.ui.screens

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.AmountParser
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*

/** Первый запуск: три коротких экрана и пара настроек. Можно сразу посмотреть на примере. */
@Composable
fun OnboardingScreen(store: SpendStore) {
    val c = LocalSpend.current
    val ctx = LocalContext.current
    var page by remember { mutableIntStateOf(0) }
    var name by remember { mutableStateOf("") }
    var currency by remember { mutableStateOf(store.value.settings.baseCurrency) }
    var budget by remember { mutableStateOf("") }
    data class Slide(val title: Int, val sub: Int, val icon: ImageVector, val tint: Color)
    val slides = listOf(
        Slide(R.string.ob1_title, R.string.ob1_sub, Icons.Rounded.Bolt, Palette.indigo),
        Slide(R.string.ob2_title, R.string.ob2_sub, Icons.Rounded.PieChart, Palette.income),
        Slide(R.string.ob3_title, R.string.ob3_sub, Icons.Rounded.Lock, Palette.violet),
    )
    val tint = slides.getOrNull(page)?.tint ?: Palette.blue

    fun finish() {
        store.change { d ->
            d.copy(
                accounts = d.accounts.map { it.copy(currency = currency) },
                settings = d.settings.copy(onboarded = true, userName = name.trim(), baseCurrency = currency, monthlyBudget = AmountParser.parse(budget)?.takeIf { it > 0 }),
            )
        }
    }

    Column(Modifier.fillMaxSize().backdrop(tint).statusBarsPadding().navigationBarsPadding().padding(DS.s20)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
            if (page < slides.size) TextButton({ page = slides.size }) { Text(stringResource(R.string.skip), color = c.secondary) }
        }
        AnimatedContent(page, Modifier.weight(1f), transitionSpec = { fadeIn() togetherWith fadeOut() }, label = "ob") { p ->
            if (p < slides.size) {
                val s = slides[p]
                Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.Bottom) {
                    Box(Modifier.size(120.dp).clip(RoundedCornerShape(36.dp)).background(s.tint.copy(alpha = 0.2f)), contentAlignment = Alignment.Center) {
                        Icon(s.icon, null, tint = s.tint, modifier = Modifier.size(56.dp))
                    }
                    Spacer(Modifier.height(DS.s32))
                    Text(stringResource(s.title), fontSize = 34.sp, lineHeight = 38.sp, fontWeight = FontWeight.Bold)
                    Spacer(Modifier.height(DS.s12))
                    Text(stringResource(s.sub), style = MaterialTheme.typography.bodyLarge, color = c.secondary)
                    Spacer(Modifier.height(DS.s32))
                }
            } else {
                Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(DS.s12)) {
                    Spacer(Modifier.height(DS.s16))
                    Text(stringResource(R.string.setup_title), fontSize = 30.sp, fontWeight = FontWeight.Bold)
                    Text(stringResource(R.string.setup_sub), color = c.secondary)
                    Text(stringResource(R.string.your_name), style = MaterialTheme.typography.labelLarge, color = c.secondary)
                    OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth(), singleLine = true, placeholder = { Text(stringResource(R.string.name_optional)) }, shape = RoundedCornerShape(16.dp))
                    Text(stringResource(R.string.base_currency), style = MaterialTheme.typography.labelLarge, color = c.secondary)
                    Row(horizontalArrangement = Arrangement.spacedBy(DS.s8)) {
                        listOf("EUR", "USD", "RON", "UAH", "KZT").forEach { cur -> Chip(cur, cur == currency) { currency = cur } }
                    }
                    Text(stringResource(R.string.month_budget), style = MaterialTheme.typography.labelLarge, color = c.secondary)
                    OutlinedTextField(budget, { budget = it }, Modifier.fillMaxWidth(), singleLine = true, shape = RoundedCornerShape(16.dp),
                        placeholder = { Text(stringResource(R.string.budget_example)) }, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal))
                    Text(stringResource(R.string.budget_hint), style = MaterialTheme.typography.bodySmall, color = c.tertiary)
                }
            }
        }
        Row(Modifier.fillMaxWidth().padding(vertical = DS.s12), horizontalArrangement = Arrangement.Center) {
            repeat(slides.size + 1) { i ->
                Box(Modifier.padding(3.dp).height(6.dp).width(if (i == page) 22.dp else 6.dp).clip(CircleShape).background(if (i == page) c.ink else c.tertiary))
            }
        }
        PrimaryButton(stringResource(if (page < slides.size) R.string.next else R.string.start), Modifier.fillMaxWidth()) {
            if (page < slides.size) page++ else finish()
        }
        TextButton({ store.change { Demo.data(ctx) } }, Modifier.fillMaxWidth()) { Text(stringResource(R.string.see_example), color = c.secondary) }
    }
}
