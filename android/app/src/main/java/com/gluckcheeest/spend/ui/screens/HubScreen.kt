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
        Tile("goals", stringResource(R.string.goals), stringResource(R.string.n_items, d.goals.count { it.completedAt == null }), Icons.Rounded.TrackChanges, Palette.coral),
        Tile("subscriptions", stringResource(R.string.subscriptions), Money.format(d.monthlySubscriptions, base, false) + stringResource(R.string.per_month_suffix), Icons.Rounded.Autorenew, Palette.indigo),
        Tile("accounts", stringResource(R.string.accounts), Money.format(d.netWorth, base, false), Icons.Rounded.AccountBalanceWallet, Palette.blue),
        Tile("debts", stringResource(R.string.debts), stringResource(R.string.n_items, d.debtNets().size), Icons.Rounded.Handshake, Palette.coral),
        Tile("pets", stringResource(R.string.cat_pets), stringResource(R.string.n_items, d.pets.count { !it.archived }), Icons.Rounded.Pets, Palette.coral),
        Tile("categories", stringResource(R.string.categories), stringResource(R.string.n_items, d.categories.count { it.parentID == null }), Icons.Rounded.Folder, Palette.sky),
        Tile("split", stringResource(R.string.split_bill), stringResource(R.string.split_sub), Icons.Rounded.Groups, Palette.violet),
        Tile("settings", stringResource(R.string.settings), stringResource(R.string.settings_sub), Icons.Rounded.Settings, Palette.indigo),
    )
    data class Row2(val route: String, val title: String, val icon: ImageVector, val tint: Color)
    val groups = listOf(
        R.string.hub_money to listOf(
            Row2("forecast", stringResource(R.string.forecast), Icons.Rounded.Insights, Palette.indigo),
            Row2("score", stringResource(R.string.your_score), Icons.Rounded.Speed, Palette.income),
            Row2("calendar", stringResource(R.string.payments_calendar), Icons.Rounded.CalendarMonth, Palette.coral),
            Row2("assets", stringResource(R.string.assets), Icons.Rounded.ShowChart, Palette.income),
            Row2("loan", stringResource(R.string.loan), Icons.Rounded.Calculate, Palette.sky),
            Row2("currency", stringResource(R.string.currency), Icons.Rounded.CurrencyExchange, Palette.cyan),
        ),
        R.string.hub_input to listOf(
            Row2("scan", stringResource(R.string.scan_receipt), Icons.Rounded.DocumentScanner, Palette.blue),
            Row2("sms", stringResource(R.string.bank_sms), Icons.Rounded.Sms, Palette.lime),
            Row2("templates", stringResource(R.string.templates), Icons.Rounded.Bookmark, Palette.violet),
            Row2("rules", stringResource(R.string.rules), Icons.Rounded.AutoFixHigh, Palette.cyan),
            Row2("shopping", stringResource(R.string.shopping), Icons.Rounded.ShoppingCart, Palette.blue),
            Row2("import", stringResource(R.string.import_csv), Icons.Rounded.UploadFile, Palette.lime),
        ),
        R.string.hub_life to listOf(
            Row2("trips", stringResource(R.string.trips), Icons.Rounded.Flight, Palette.sky),
            Row2("family", stringResource(R.string.family), Icons.Rounded.FamilyRestroom, Palette.violet),
            Row2("trackers", stringResource(R.string.quit_habit), Icons.Rounded.SmokeFree, Palette.income),
            Row2("wishlist", stringResource(R.string.wishlist), Icons.Rounded.Favorite, Palette.magenta),
            Row2("warranties", stringResource(R.string.warranties), Icons.Rounded.VerifiedUser, Palette.sky),
            Row2("loyalty", stringResource(R.string.loyalty), Icons.Rounded.CreditCard, Palette.lime),
            Row2("prices", stringResource(R.string.prices), Icons.Rounded.ShoppingBasket, Palette.coral),
            Row2("work", stringResource(R.string.work), Icons.Rounded.Work, Palette.sky),
            Row2("business", stringResource(R.string.business), Icons.Rounded.Storefront, Palette.income),
        ),
        R.string.hub_review to listOf(
            Row2("week", stringResource(R.string.week_stories), Icons.Rounded.AutoStories, Palette.indigo),
            Row2("year", stringResource(R.string.year_recap), Icons.Rounded.Celebration, Palette.violet),
            Row2("merchants", stringResource(R.string.merchants), Icons.Rounded.Store, Palette.blue),
            Row2("tags", stringResource(R.string.tags), Icons.Rounded.Tag, Palette.blue),
            Row2("history", stringResource(R.string.history), Icons.Rounded.History, Palette.violet),
        ),
        R.string.hub_app to listOf(
            Row2("appearance", stringResource(R.string.appearance), Icons.Rounded.Palette, Palette.coral),
            Row2("help", stringResource(R.string.help), Icons.Rounded.HelpOutline, Palette.blue),
        ),
    )
    Column(Modifier.fillMaxSize().backdrop(Palette.indigo).verticalScroll(rememberScrollState()).statusBarsPadding().padding(horizontal = DS.s16).padding(bottom = 120.dp)) {
        Text(stringResource(R.string.sections), style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold, modifier = Modifier.padding(vertical = DS.s16))
        SpendCard(tint = Palette.violet, onClick = { open("ask") }, modifier = Modifier.padding(bottom = DS.s12)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(44.dp).clip(RoundedCornerShape(14.dp)).background(Palette.violet.copy(alpha = 0.18f)), contentAlignment = Alignment.Center) { Icon(Icons.Rounded.AutoAwesome, null, tint = Palette.violet) }
                Spacer(Modifier.width(DS.s12))
                Column(Modifier.weight(1f)) {
                    Text(stringResource(R.string.ask_spend), style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                    Text(stringResource(R.string.ask_ex1), style = MaterialTheme.typography.bodySmall, color = c.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                Icon(Icons.Rounded.ChevronRight, null, tint = c.tertiary)
            }
        }
        tiles.chunked(2).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(DS.s12), modifier = Modifier.padding(bottom = DS.s12).height(IntrinsicSize.Min)) {
                row.forEach { t ->
                    SpendCard(Modifier.weight(1f).fillMaxHeight(), tint = t.tint, onClick = { open(t.route) }) {
                        Box(Modifier.size(44.dp).clip(RoundedCornerShape(14.dp)).background(t.tint.copy(alpha = 0.18f)), contentAlignment = Alignment.Center) {
                            Icon(t.icon, null, tint = t.tint)
                        }
                        Spacer(Modifier.height(DS.s12))
                        Text(t.title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold, maxLines = 2, overflow = TextOverflow.Ellipsis, minLines = 1)
                        Text(t.sub, style = MaterialTheme.typography.bodySmall, color = c.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                }
                if (row.size == 1) Spacer(Modifier.weight(1f))
            }
        }
        groups.forEach { (title, rows) ->
            SectionLabel(stringResource(title))
            SpendCard(padding = 0.dp, modifier = Modifier.padding(bottom = DS.s12)) {
                rows.forEachIndexed { i, r ->
                    SettingRow(r.icon, r.tint, r.title) { open(r.route) }
                    if (i < rows.lastIndex) HorizontalDivider(Modifier.padding(start = 60.dp), color = c.line)
                }
            }
        }
    }
}
