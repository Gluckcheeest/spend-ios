package com.gluckcheeest.spend.ui

import androidx.compose.animation.*
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.List
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.SpendStore
import com.gluckcheeest.spend.ui.screens.*
import com.gluckcheeest.spend.ui.theme.*

private data class Tab(val route: String, val title: Int, val icon: ImageVector)

private val tabs = listOf(
    Tab("home", R.string.tab_home, Icons.Rounded.Home),
    Tab("transactions", R.string.tab_transactions, Icons.AutoMirrored.Rounded.List),
    Tab("analytics", R.string.tab_analytics, Icons.Rounded.BarChart),
    Tab("hub", R.string.tab_sections, Icons.Rounded.GridView),
)

/** Корень приложения: вкладки внизу, плавающая кнопка «+», переходы между разделами. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SpendApp(store: SpendStore, startRoute: String = "home", startEntry: Boolean = false, nav: NavHostController = rememberNavController()) {
    val d by store.data.collectAsState()
    var entry by remember { mutableStateOf(startEntry) }
    val toast by store.toast.collectAsState()
    SpendTheme(d.settings.theme, d.settings.accentHex) {
        val c = LocalSpend.current
        val back by nav.currentBackStackEntryAsState()
        val route = back?.destination?.route ?: startRoute
        val open: (String) -> Unit = { nav.navigate(it) { launchSingleTop = true } }
        val goBack: () -> Unit = { nav.popBackStack() }
        if (!d.settings.onboarded) {
            OnboardingScreen(store)
            return@SpendTheme
        }
        Box(Modifier.fillMaxSize().background(c.bg)) {
            NavHost(nav, startRoute, enterTransition = { fadeIn() + slideInHorizontally { it / 8 } }, exitTransition = { fadeOut() }) {
                composable("home") { HomeScreen(store, open) { entry = true } }
                composable("transactions") { TransactionsScreen(store, open, null) }
                composable("analytics") { AnalyticsScreen(store, open, null) }
                composable("hub") { HubScreen(store, open) }
                composable("budgets") { BudgetsScreen(store, goBack) }
                composable("accounts") { AccountsScreen(store, goBack) }
                composable("subscriptions") { SubscriptionsScreen(store, goBack) }
                composable("goals") { GoalsScreen(store, goBack, open) }
                composable("goal/{id}") { GoalDetailScreen(store, it.arguments?.getString("id") ?: "", goBack) }
                composable("debts") { DebtsScreen(store, goBack) }
                composable("pets") { PetsScreen(store, goBack) }
                composable("categories") { CategoriesScreen(store, goBack) }
                composable("split") { SplitScreen(store, goBack) }
                composable("settings") { SettingsScreen(store, goBack) }
                composable("ask") { AskScreen(store, goBack) }
                composable("scan") { ScanScreen(store, goBack) }
                composable("scan/{src}") { ScanScreen(store, goBack, start = it.arguments?.getString("src")) }
                composable("trips") { TripsScreen(store, goBack) }
                composable("family") { FamilyScreen(store, goBack) }
                composable("trackers") { TrackersScreen(store, goBack) }
                composable("templates") { TemplatesScreen(store, goBack) }
                composable("rules") { RulesScreen(store, goBack) }
                composable("history") { HistoryScreen(store, goBack) }
                composable("wishlist") { WishlistScreen(store, goBack) }
                composable("shopping") { ShoppingScreen(store, goBack) }
                composable("merchants") { MerchantsScreen(store, goBack) }
                composable("tags") { TagsScreen(store, goBack) }
                composable("sms") { BankSmsScreen(store, goBack) }
                composable("year") { YearRecapScreen(store, goBack) }
                composable("week") { WeekStoriesScreen(store, goBack) }
                composable("warranties") { WarrantiesScreen(store, goBack) }
                composable("loyalty") { LoyaltyScreen(store, goBack) }
                composable("prices") { PricesScreen(store, goBack) }
                composable("loan") { LoanScreen(goBack, store.value.settings.baseCurrency) }
                composable("work") { WorkScreen(store, goBack) }
                composable("business") { BusinessScreen(store, goBack) }
                composable("assets") { AssetsScreen(store, goBack) }
                composable("calendar") { PaymentsCalendarScreen(store, goBack) }
                composable("upcoming") { UpcomingScreen(store, goBack, open) }
                composable("forecast") { ForecastScreen(store, goBack) }
                composable("score") { ScoreScreen(store, goBack) }
                composable("currency") { CurrencyScreen(store, goBack) }
                composable("appearance") { AppearanceScreen(store, goBack) }
                composable("import") { ImportScreen(store, goBack) }
                composable("help") { HelpScreen(goBack) }
                composable("txn/{id}") { TxnDetail(store, it.arguments?.getString("id") ?: "", goBack) }
            }
            if (tabs.any { it.route == route }) {
                BottomBar(route, { r -> nav.navigate(r) { popUpTo("home") { saveState = true }; launchSingleTop = true; restoreState = true } }, { src -> open("scan/$src") }) { entry = true }
            }
            toast?.let { t ->
                LaunchedEffect(t) { kotlinx.coroutines.delay(4000); store.hideToast() }
                Snackbar(Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(16.dp).padding(bottom = 80.dp),
                    action = { if (t.undo != null) TextButton({ store.undo() }) { Text(stringResource(R.string.undo)) } }) { Text(t.text) }
            }
        }
        if (entry) {
            ModalBottomSheet({ entry = false }, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = c.bg, dragHandle = { BottomSheetDefaults.DragHandle() }) {
                EntryContent(store) { entry = false }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun BoxScope.BottomBar(route: String, select: (String) -> Unit, scan: (String) -> Unit, add: () -> Unit) {
    val c = LocalSpend.current
    Row(Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(horizontal = DS.s16, vertical = DS.s10), verticalAlignment = Alignment.CenterVertically) {
        Row(
            Modifier.weight(1f).shadow(16.dp, CircleShape).clip(CircleShape).background(c.card.copy(alpha = 0.96f))
                .then(if (c.dark) Modifier.border(1.dp, Color.White.copy(alpha = 0.08f), CircleShape) else Modifier).padding(4.dp),
        ) {
            tabs.forEach { t ->
                val on = t.route == route
                Column(
                    Modifier.weight(1f).clip(CircleShape).background(if (on) c.raised else Color.Transparent)
                        .clickable(role = Role.Tab) { select(t.route) }.semantics { selected = on }.padding(vertical = 6.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Icon(t.icon, null, tint = if (on) c.ink else c.secondary)
                    Text(stringResource(t.title), fontSize = 10.sp, fontWeight = FontWeight.SemiBold, color = if (on) c.ink else c.secondary, maxLines = 1)
                }
            }
        }
        Spacer(Modifier.width(DS.s10))
        // Касание — ввод траты, долгое нажатие — скан: камера, фото, файл.
        var menu by remember { mutableStateOf(false) }
        Box {
            Box(Modifier.size(58.dp).shadow(16.dp, CircleShape).clip(CircleShape).background(c.card)
                .combinedClickable(role = Role.Button, onLongClickLabel = stringResource(R.string.scan_menu), onLongClick = { menu = true }, onClick = add), contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.Add, stringResource(R.string.add_expense), tint = c.ink, modifier = Modifier.size(28.dp))
            }
            DropdownMenu(menu, { menu = false }, shape = RoundedCornerShape(20.dp), containerColor = c.card) {
                Text(stringResource(R.string.scan_menu), color = c.secondary, style = MaterialTheme.typography.labelMedium, modifier = Modifier.padding(horizontal = 16.dp, vertical = 6.dp))
                listOf(Triple("camera", R.string.take_photo, Icons.Rounded.PhotoCamera), Triple("photos", R.string.choose_photo, Icons.Rounded.PhotoLibrary),
                    Triple("file", R.string.scan_file, Icons.Rounded.Description)).forEach { (src, title, ic) ->
                    DropdownMenuItem({ Text(stringResource(title)) }, { menu = false; scan(src) }, leadingIcon = { Icon(ic, null) })
                }
            }
        }
    }
}
