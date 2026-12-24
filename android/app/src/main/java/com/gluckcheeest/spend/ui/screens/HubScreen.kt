package com.gluckcheeest.spend.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*

/** «Разделы»: всё приложение плитками, у каждого раздела свой цвет. */
@Composable
fun HubScreen(store: SpendStore, open: (String) -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    val base = d.settings.baseCurrency
    data class Tile(val route: String, val title: String, val sub: String, val icon: ImageVector, val tint: Color)
    val budget = d.settings.monthlyBudget
    val tiles = listOf(
        Tile("budgets", stringResource(R.string.budgets), budget?.let { stringResource(R.string.spent_pct, (d.spentThisMonth / it * 100).toInt()) } ?: stringResource(R.string.not_set), Icons.Rounded.PieChart, Palette.income),
        Tile("analytics", stringResource(R.string.analytics), Money.format(d.spentThisMonth, base, false), Icons.Rounded.BarChart, Palette.violet),
        Tile("goals", stringResource(R.string.goals), stringResource(R.string.n_items, d.goals.size), Icons.Rounded.TrackChanges, Palette.coral),
        Tile("subscriptions", stringResource(R.string.subscriptions), Money.format(d.monthlySubscriptions, base, false) + stringResource(R.string.per_month_suffix), Icons.Rounded.Autorenew, Palette.indigo),
        Tile("accounts", stringResource(R.string.accounts), Money.format(d.netWorth, base, false), Icons.Rounded.AccountBalanceWallet, Palette.blue),
        Tile("debts", stringResource(R.string.debts), stringResource(R.string.n_items, d.debtNets().size), Icons.Rounded.Handshake, Palette.coral),
        Tile("pets", stringResource(R.string.cat_pets), stringResource(R.string.n_items, d.pets.count { !it.archived }), Icons.Rounded.Pets, Palette.coral),
        Tile("categories", stringResource(R.string.categories), stringResource(R.string.n_items, d.categories.count { it.parentID == null }), Icons.Rounded.Folder, Palette.sky),
        Tile("split", stringResource(R.string.split_bill), stringResource(R.string.split_sub), Icons.Rounded.Groups, Palette.violet),
        Tile("settings", stringResource(R.string.settings), stringResource(R.string.settings_sub), Icons.Rounded.Settings, Palette.indigo),
    )
    Column(Modifier.fillMaxSize().backdrop(Palette.indigo).verticalScroll(rememberScrollState()).statusBarsPadding().padding(horizontal = DS.s16).padding(bottom = 120.dp)) {
        Text(stringResource(R.string.sections), style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold, modifier = Modifier.padding(vertical = DS.s16))
        tiles.chunked(2).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(DS.s12), modifier = Modifier.padding(bottom = DS.s12)) {
                row.forEach { t ->
                    SpendCard(Modifier.weight(1f), tint = t.tint, onClick = { open(t.route) }) {
                        Box(Modifier.size(44.dp).clip(RoundedCornerShape(14.dp)).background(t.tint.copy(alpha = 0.18f)), contentAlignment = Alignment.Center) {
                            Icon(t.icon, null, tint = t.tint)
                        }
                        Spacer(Modifier.height(DS.s12))
                        Text(t.title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(t.sub, style = MaterialTheme.typography.bodySmall, color = c.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                }
                if (row.size == 1) Spacer(Modifier.weight(1f))
            }
        }
    }
}
