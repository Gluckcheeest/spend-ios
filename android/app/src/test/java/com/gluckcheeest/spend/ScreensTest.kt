package com.gluckcheeest.spend

import android.app.Application
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.navigation.compose.rememberNavController
import androidx.test.core.app.ApplicationProvider
import com.github.takahirom.roborazzi.ExperimentalRoborazziApi
import com.github.takahirom.roborazzi.captureRoboImage
import com.github.takahirom.roborazzi.captureScreenRoboImage
import com.gluckcheeest.spend.data.Demo
import com.gluckcheeest.spend.data.SpendStore
import com.gluckcheeest.spend.ui.SpendApp
import com.gluckcheeest.spend.ui.screens.contribute
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.ParameterizedRobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** Снимки экранов без эмулятора (Robolectric + Roborazzi): тёмная и светлая тема, русский и английский. */
@RunWith(ParameterizedRobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w393dp-h852dp-xxhdpi")
class ScreensTest(private val lang: String, private val theme: Int, private val route: String, private val entry: Boolean) {
    @get:Rule val compose = createComposeRule()

    companion object {
        private val routes = listOf("home", "transactions", "analytics", "hub", "budgets", "accounts", "subscriptions", "goals", "debts", "pets", "categories", "split", "settings",
            "ask", "scan", "trips", "family", "trackers", "templates", "rules", "history", "wishlist", "shopping", "merchants", "tags", "sms",
            "year", "week", "warranties", "loyalty", "prices", "loan", "work", "business", "assets", "calendar", "forecast", "score", "currency",
            "appearance", "import", "help")
        /** Состояния, до которых не дойти без камеры: распознанный чек и открытая карта со штрихкодом. */
        /** Экраны в отдельном окне (Dialog): снимаем весь экран. */
        private val dialogs = setOf("goal-new", "goal-pad", "goal-celebrate")
        private val extra = listOf("scan-result", "loyalty-card", "goal-new", "goal-detail", "goal-pad", "goal-reached", "goal-celebrate", "goals-done", "scan-statement", "scan-processing", "upcoming", "upcoming-month")

        @JvmStatic
        @ParameterizedRobolectricTestRunner.Parameters(name = "{0}-{1}-{2}-{3}")
        fun params(): List<Array<Any>> {
            val out = mutableListOf<Array<Any>>()
            // SHOT_LANGS=all — все 7 языков (по ручному запуску), иначе русский и английский.
            val langs = if (System.getenv("SHOT_LANGS") == "all") listOf("ru", "en", "es", "fr", "kk", "uk", "ro") else listOf("ru", "en")
            for (lang in langs) for (theme in listOf(1, 2)) {
                if (lang != "ru" && theme == 2) continue
                (routes + extra).forEach { out += arrayOf(lang, theme, it, false) }
                out += arrayOf(lang, theme, "home", true)
                out += arrayOf(lang, theme, "onboarding", false)
            }
            return out
        }
    }

    @OptIn(ExperimentalRoborazziApi::class)
    @Test fun shoot() {
        RuntimeEnvironment.setQualifiers("$lang-w393dp-h852dp-xxhdpi")
        // Числа, даты и месяцы — по языку снимка, как на телефоне.
        java.util.Locale.setDefault(java.util.Locale.forLanguageTag(lang))
        val ctx = ApplicationProvider.getApplicationContext<Application>()
        val d = if (route == "onboarding") com.gluckcheeest.spend.data.Defaults.fresh(ctx) else Demo.data(ctx)
        val store = SpendStore.memory(d.copy(settings = d.settings.copy(theme = theme)))
        val receipt = listOf("S.C. LIDL ROMANIA S.R.L.", "CIF RO1234567", "LAPTE 1,5% 1L 6,49", "PAINE FELIATA 3,20", "BANANE 0,812 KG 4,05",
            "Reducere Lidl Plus -1,00", "TOTAL 12,74", "CARD 12,74", "24.12.2026 14:05")
        // Состояния цели готовим до показа: собранная цель, завершённая цель.
        if (route in setOf("goal-reached", "goal-celebrate", "goals-done", "scan-statement", "scan-processing", "upcoming", "upcoming-month")) store.value.goals[1].let { g -> store.contribute(g.id, g.target - g.saved) }
        if (route == "goals-done") store.change { d2 -> d2.copy(goals = d2.goals.mapIndexed { i, it -> if (i == 1) it.copy(completedAt = System.currentTimeMillis()) else it }) }
        compose.setContent {
            when (route) {
                "scan-result" -> com.gluckcheeest.spend.ui.theme.SpendTheme(theme) { com.gluckcheeest.spend.ui.screens.ScanScreen(store, {}, demoLines = receipt) }
                "loyalty-card" -> com.gluckcheeest.spend.ui.theme.SpendTheme(theme) { com.gluckcheeest.spend.ui.screens.LoyaltyScreen(store, {}, initialShown = 0) }
                "scan-statement" -> com.gluckcheeest.spend.ui.theme.SpendTheme(theme) {
                    com.gluckcheeest.spend.ui.screens.ScanScreen(store, {}, demoStatement = listOf("Вчера −129,40 €", "Pingo Doce", "Карта ·· 4417 · Продукты", "45,90 €", "Bolt", "Такси", "−12,50 €",
                        "Majestic Café 23,00 €", "Зарплата +3 200,00 €", "22.12.2026", "Zara −59,99 €", "Netflix −15,99 €"))
                }
                "upcoming", "upcoming-month" -> com.gluckcheeest.spend.ui.theme.SpendTheme(theme) {
                    com.gluckcheeest.spend.ui.screens.UpcomingScreen(store, {}, {}, startExpanded = route == "upcoming-month")
                }
                "scan-processing" -> com.gluckcheeest.spend.ui.theme.SpendTheme(theme) { com.gluckcheeest.spend.ui.screens.ScanScreen(store, {}, demoProcessing = true) }
                "goal-new" -> com.gluckcheeest.spend.ui.theme.SpendTheme(theme) {
                    com.gluckcheeest.spend.ui.screens.GoalComposer(store, null, initialName = ctx.getString(R.string.goal_idea_trip)) {}
                }
                "goal-detail", "goal-pad", "goal-reached", "goal-celebrate" -> {
                    val g = store.value.goals[1]
                    com.gluckcheeest.spend.ui.theme.SpendTheme(theme) {
                        com.gluckcheeest.spend.ui.screens.GoalDetailScreen(store, g.id, {}, startPad = route == "goal-pad", startCelebrate = route == "goal-celebrate")
                    }
                }
                "goals-done" -> {
                    com.gluckcheeest.spend.ui.theme.SpendTheme(theme) { com.gluckcheeest.spend.ui.screens.GoalsScreen(store, {}, {}) }
                }
                else -> SpendApp(store, startRoute = if (route == "onboarding") "home" else route, startEntry = entry, nav = rememberNavController())
            }
        }
        compose.waitForIdle()
        val name = "$lang-${if (theme == 1) "dark" else "light"}-$route${if (entry) "-entry" else ""}"
        val path = "build/outputs/roborazzi/$name.png"
        // Лист ввода — отдельное окно поверх экрана: снимаем весь экран.
        if (entry || route in dialogs) captureScreenRoboImage(path) else compose.onRoot().captureRoboImage(path)
    }
}
