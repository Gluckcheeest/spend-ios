package com.gluckcheeest.spend.widget

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.*
import androidx.glance.action.actionStartActivity
import androidx.glance.action.clickable
import androidx.glance.appwidget.action.actionStartActivity as startIntent
import androidx.glance.appwidget.*
import androidx.glance.layout.*
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.gluckcheeest.spend.MainActivity
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.SpendStore
import com.gluckcheeest.spend.logic.*

private val ink = ColorProvider(Color.White)
private val dim = ColorProvider(Color(0xFF9A9AA3))

/** Сводка: сколько осталось в бюджете и сколько потрачено сегодня. */
class SummaryWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val d = SpendStore.get(context).value
        val base = d.settings.baseCurrency
        val b = d.settings.monthlyBudget
        val left = if (b != null) b - d.spentThisMonth else null
        provideContent {
            Column(
                GlanceModifier.fillMaxSize().cornerRadius(22.dp).background(Color(0xFF0B0B10)).padding(14.dp)
                    .clickable(actionStartActivity<MainActivity>()),
            ) {
                Text(context.getString(if (left != null) R.string.left else R.string.spent_this_month), style = TextStyle(color = dim, fontSize = 12.sp))
                Text(Money.format(left ?: d.spentThisMonth, base, decimals = false), style = TextStyle(color = ink, fontSize = 26.sp, fontWeight = FontWeight.Bold))
                Spacer(GlanceModifier.defaultWeight())
                Text(context.getString(R.string.today), style = TextStyle(color = dim, fontSize = 12.sp))
                Text(Money.format(d.spentToday, base), style = TextStyle(color = ColorProvider(Color(0xFFFFB27A)), fontSize = 16.sp, fontWeight = FontWeight.Bold))
            }
        }
    }
}

class SummaryWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = SummaryWidget()
}

/** Быстрая трата: одна кнопка — сразу ввод суммы. */
class QuickAddWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val d = SpendStore.get(context).value
        val open = Intent(Intent.ACTION_VIEW, Uri.parse("spend://add"), context, MainActivity::class.java)
        provideContent {
            Column(
                GlanceModifier.fillMaxSize().cornerRadius(22.dp).background(Color(0xFF0B0B10)).padding(14.dp).clickable(startIntent(open)),
                verticalAlignment = Alignment.Vertical.CenterVertically, horizontalAlignment = Alignment.Horizontal.CenterHorizontally,
            ) {
                Text("+", style = TextStyle(color = ink, fontSize = 40.sp, fontWeight = FontWeight.Bold))
                Text(context.getString(R.string.add_expense), style = TextStyle(color = ink, fontSize = 13.sp, fontWeight = FontWeight.Medium))
                Text(Money.format(d.spentToday, d.settings.baseCurrency), style = TextStyle(color = dim, fontSize = 12.sp))
            }
        }
    }
}

class QuickAddWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = QuickAddWidget()
}
