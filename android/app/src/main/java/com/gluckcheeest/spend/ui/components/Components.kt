package com.gluckcheeest.spend.ui.components

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.*
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.theme.*
import java.time.format.DateTimeFormatter

/** Иконки категорий и разделов (имена — общие для данных). */
fun icon(name: String): ImageVector = when (name) {
    "cart" -> Icons.Rounded.ShoppingCart; "basket" -> Icons.Rounded.ShoppingBasket; "carrot" -> Icons.Rounded.Grass
    "fork" -> Icons.Rounded.Restaurant; "coffee" -> Icons.Rounded.LocalCafe; "wine" -> Icons.Rounded.WineBar
    "delivery" -> Icons.Rounded.DeliveryDining; "car" -> Icons.Rounded.DirectionsCar; "taxi" -> Icons.Rounded.LocalTaxi
    "fuel" -> Icons.Rounded.LocalGasStation; "bus" -> Icons.Rounded.DirectionsBus; "home" -> Icons.Rounded.Home
    "key" -> Icons.Rounded.Key; "bolt" -> Icons.Rounded.Bolt; "antenna" -> Icons.Rounded.CellTower
    "wifi" -> Icons.Rounded.Wifi; "play" -> Icons.Rounded.PlayCircle; "bag" -> Icons.Rounded.ShoppingBag
    "shirt" -> Icons.Rounded.Checkroom; "computer" -> Icons.Rounded.Computer; "heart" -> Icons.Rounded.Favorite
    "pills" -> Icons.Rounded.Medication; "run" -> Icons.AutoMirrored.Rounded.DirectionsRun; "game" -> Icons.Rounded.SportsEsports
    "plane" -> Icons.Rounded.Flight; "school" -> Icons.Rounded.School; "gift" -> Icons.Rounded.CardGiftcard
    "paw" -> Icons.Rounded.Pets; "child" -> Icons.Rounded.ChildCare; "percent" -> Icons.Rounded.Percent
    "grid" -> Icons.Rounded.GridView; "cash" -> Icons.Rounded.Payments; "work" -> Icons.Rounded.Work
    "store" -> Icons.Rounded.Storefront; "undo" -> Icons.AutoMirrored.Rounded.Undo; "plus" -> Icons.Rounded.AddCircle
    "shield" -> Icons.Rounded.Shield; "target" -> Icons.Rounded.TrackChanges; "card" -> Icons.Rounded.CreditCard
    "wallet" -> Icons.Rounded.AccountBalanceWallet; "savings" -> Icons.Rounded.Savings; "repeat" -> Icons.Rounded.Autorenew
    "chart" -> Icons.Rounded.BarChart; "pie" -> Icons.Rounded.PieChart; "people" -> Icons.Rounded.Groups
    "debt" -> Icons.Rounded.Handshake; "settings" -> Icons.Rounded.Settings; "folder" -> Icons.Rounded.Folder
    "bank" -> Icons.Rounded.AccountBalance; "sparkles" -> Icons.Rounded.AutoAwesome
    "phone" -> Icons.Rounded.Smartphone; "laptop" -> Icons.Rounded.Laptop; "house" -> Icons.Rounded.House
    "bike" -> Icons.Rounded.PedalBike; "camera" -> Icons.Rounded.PhotoCamera; "medical" -> Icons.Rounded.MedicalServices
    "ring" -> Icons.Rounded.Diamond; "check" -> Icons.Rounded.CheckCircle
    else -> Icons.Rounded.Category
}

fun accountIcon(k: AccountKind) = when (k) {
    AccountKind.card -> "card"; AccountKind.cash -> "cash"; AccountKind.savings -> "savings"; AccountKind.credit -> "bank"; AccountKind.other -> "wallet"
}

/** Карточка: поверхность со скруглением, мягкая тень в светлой теме, свет снизу у карточек со смыслом. */
@Composable
fun SpendCard(modifier: Modifier = Modifier, tint: Color? = null, padding: Dp = DS.s16, onClick: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
    val c = LocalSpend.current
    val shape = RoundedCornerShape(DS.radius)
    Column(
        modifier
            .fillMaxWidth()
            .then(if (c.dark) Modifier else Modifier.shadow(10.dp, shape, ambientColor = Palette.hex(0x1E2440).copy(alpha = 0.10f), spotColor = Palette.hex(0x1E2440).copy(alpha = 0.10f)))
            .clip(shape)
            .background(c.card)
            .then(if (tint != null) Modifier.drawBehind {
                drawRect(Brush.verticalGradient(listOf(Color.Transparent, tint.copy(alpha = if (c.dark) 0.24f else 0.10f)), startY = size.height * 0.35f))
            } else Modifier)
            .then(if (c.dark) Modifier.border(1.dp, Color.White.copy(alpha = 0.06f), shape) else Modifier)
            .then(if (onClick != null) Modifier.clickable(role = Role.Button, onClick = onClick) else Modifier)
            .padding(padding),
        content = content,
    )
}

@Composable
fun CardHeader(icon: ImageVector, title: String, tint: Color, trailing: @Composable RowScope.() -> Unit = {}) {
    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth().padding(bottom = DS.s10)) {
        Icon(icon, null, tint = tint, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(DS.s8))
        Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f).semantics { heading() })
        trailing()
    }
}

@Composable
fun SectionLabel(text: String, modifier: Modifier = Modifier) {
    Text(text, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, modifier = modifier.padding(top = DS.s8, bottom = DS.s8).semantics { heading() })
}

/** Крупная сумма: целая часть крупно, копейки и валюта мельче и светлее. */
@Composable
fun BigAmount(value: Double, currency: String, size: TextUnit = 44.sp, color: Color = LocalSpend.current.ink, hidden: Boolean = false) {
    val c = LocalSpend.current
    val (whole, cents) = Money.split(value)
    val spoken = Money.format(value, currency)
    Row(verticalAlignment = Alignment.Bottom, modifier = Modifier.semantics(mergeDescendants = true) { contentDescription = spoken }) {
        Text(if (hidden) "•••" else whole, fontSize = size, fontWeight = FontWeight.Bold, color = color, style = NumberStyle, letterSpacing = (-1).sp)
        if (!hidden) Text("$cents ${Money.symbol(currency)}", fontSize = size * 0.42f, fontWeight = FontWeight.SemiBold, color = c.tertiary,
            modifier = Modifier.padding(bottom = (size.value * 0.12f).dp, start = 2.dp), style = NumberStyle)
    }
}

/** Кольцо прогресса с градиентом и анимацией. */
@Composable
fun ProgressRing(progress: Double, modifier: Modifier = Modifier, width: Dp = 14.dp, tint: Color, tint2: Color? = null, marker: Double? = null) {
    val c = LocalSpend.current
    val anim by animateFloatAsState(progress.toFloat().coerceIn(0f, 1f), spring(dampingRatio = 0.8f, stiffness = 120f), label = "ring")
    Canvas(modifier) {
        val stroke = width.toPx()
        val inset = stroke / 2
        val arcSize = Size(size.width - stroke, size.height - stroke)
        drawArc(c.raised, 0f, 360f, false, Offset(inset, inset), arcSize, style = Stroke(stroke))
        val brush = if (tint2 != null) Brush.sweepGradient(listOf(tint2, tint, tint)) else SolidColor(tint)
        rotate(-90f) {
            drawArc(brush, 0f, 360f * anim, false, Offset(inset, inset), arcSize, style = Stroke(stroke, cap = StrokeCap.Round))
        }
        marker?.let { m ->
            val a = Math.toRadians(m * 360.0 - 90.0)
            val r = (size.width - stroke) / 2
            val cx = size.width / 2; val cy = size.height / 2
            val p1 = Offset(cx + (r - stroke * 0.6f) * kotlin.math.cos(a).toFloat(), cy + (r - stroke * 0.6f) * kotlin.math.sin(a).toFloat())
            val p2 = Offset(cx + (r + stroke * 0.6f) * kotlin.math.cos(a).toFloat(), cy + (r + stroke * 0.6f) * kotlin.math.sin(a).toFloat())
            drawLine(if (c.dark) Color.White else c.ink, p1, p2, strokeWidth = 3.dp.toPx(), cap = StrokeCap.Round)
        }
    }
}

@Composable
fun CategoryIcon(cat: SpendCategory?, size: Dp = 40.dp) {
    val color = Palette.hex(cat?.colorHex ?: 0x94A3B8)
    Box(
        Modifier.size(size).clip(RoundedCornerShape(size * 0.32f)).background(color.copy(alpha = if (LocalSpend.current.dark) 0.18f else 0.14f)),
        contentAlignment = Alignment.Center,
    ) { Icon(icon(cat?.icon ?: "grid"), null, tint = color, modifier = Modifier.size(size * 0.5f)) }
}

@Composable
fun TxnRow(t: Txn, d: AppData, onClick: () -> Unit = {}) {
    val c = LocalSpend.current
    val cat = d.category(t.categoryID)
    val time = java.time.Instant.ofEpochMilli(t.date).atZone(zone).toLocalTime().format(DateTimeFormatter.ofPattern("HH:mm"))
    val sign = when (t.kind) { TxKind.expense -> "−"; TxKind.income -> "+"; TxKind.transfer -> "" }
    val title = when {
        t.kind == TxKind.transfer -> "${d.account(t.accountID)?.name ?: ""} → ${d.account(t.toAccountID)?.name ?: ""}"
        t.title.isNotBlank() -> t.title
        else -> cat?.name ?: stringResource(R.string.no_category)
    }
    val pets = d.pets.filter { it.id in t.petIDs }
    Row(
        Modifier.fillMaxWidth().clickable(onClick = onClick).padding(vertical = DS.s8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (t.kind == TxKind.transfer) {
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(13.dp)).background(c.raised), contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.SwapHoriz, null, tint = c.secondary)
            }
        } else CategoryIcon(cat)
        Spacer(Modifier.width(DS.s12))
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.bodyLarge, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Row(verticalAlignment = Alignment.CenterVertically) {
                pets.forEach { Text(it.face, fontSize = 11.sp, modifier = Modifier.padding(end = 3.dp)) }
                Text(listOfNotNull(cat?.name.takeIf { t.title.isNotBlank() }, time).joinToString(" · "),
                    style = MaterialTheme.typography.bodySmall, color = c.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
        Spacer(Modifier.width(DS.s8))
        Column(horizontalAlignment = Alignment.End) {
            Text(sign + Money.format(t.amount, t.currency), style = MaterialTheme.typography.bodyLarge.merge(NumberStyle), fontWeight = FontWeight.SemiBold,
                color = if (t.kind == TxKind.income) Palette.income else c.ink)
            if (t.currency != d.settings.baseCurrency) Text("≈ " + Money.format(d.base(t), d.settings.baseCurrency), style = MaterialTheme.typography.labelSmall, color = c.tertiary)
        }
    }
}

/** Переключатель-капсула. */
@Composable
fun <T> Segments(selection: T, items: List<Pair<T, String>>, onSelect: (T) -> Unit, modifier: Modifier = Modifier) {
    val c = LocalSpend.current
    Row(modifier.fillMaxWidth().clip(CircleShape).background(c.raised).padding(3.dp)) {
        items.forEach { (v, title) ->
            val on = v == selection
            Box(
                Modifier.weight(1f).clip(CircleShape).background(if (on) c.control else Color.Transparent)
                    .clickable(role = Role.Tab) { onSelect(v) }.padding(vertical = 8.dp),
                contentAlignment = Alignment.Center,
            ) { Text(title, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold, color = if (on) c.onControl else c.secondary, maxLines = 1) }
        }
    }
}

@Composable
fun Chip(title: String, active: Boolean = false, icon: ImageVector? = null, onClick: () -> Unit) {
    val c = LocalSpend.current
    Row(
        Modifier.clip(CircleShape).background(if (active) c.control else c.raised).clickable(onClick = onClick).padding(horizontal = 14.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        icon?.let { Icon(it, null, tint = if (active) c.onControl else c.secondary, modifier = Modifier.size(16.dp)); Spacer(Modifier.width(6.dp)) }
        Text(title, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold, color = if (active) c.onControl else c.ink, maxLines = 1)
    }
}

@Composable
fun StatusPill(text: String, tint: Color) {
    Text(text, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold, color = tint,
        modifier = Modifier.clip(CircleShape).background(tint.copy(alpha = 0.14f)).border(1.dp, tint.copy(alpha = 0.3f), CircleShape).padding(horizontal = 9.dp, vertical = 4.dp))
}

@Composable
fun PeriodPill(title: String, onBack: () -> Unit, onForward: (() -> Unit)?) {
    val c = LocalSpend.current
    Row(Modifier.clip(CircleShape).background(c.raised).padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
        IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, stringResource(R.string.a11y_previous), tint = c.ink) }
        Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold)
        IconButton(onClick = { onForward?.invoke() }, enabled = onForward != null) {
            Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, stringResource(R.string.a11y_next), tint = if (onForward != null) c.ink else c.tertiary)
        }
    }
}

@Composable
fun EmptyState(icon: ImageVector, title: String, subtitle: String, tint: Color, button: String? = null, onClick: () -> Unit = {}) {
    val c = LocalSpend.current
    Column(Modifier.fillMaxWidth().padding(vertical = DS.s32, horizontal = DS.s24), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(Modifier.size(72.dp).clip(RoundedCornerShape(24.dp)).background(tint.copy(alpha = 0.16f)), contentAlignment = Alignment.Center) {
            Icon(icon, null, tint = tint, modifier = Modifier.size(34.dp))
        }
        Spacer(Modifier.height(DS.s16))
        Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(DS.s6))
        Text(subtitle, style = MaterialTheme.typography.bodyMedium, color = c.secondary, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        button?.let { Spacer(Modifier.height(DS.s16)); PrimaryButton(it, onClick = onClick) }
    }
}

/** Главная кнопка: нейтральная — чёрная в светлой теме, белая в тёмной. */
@Composable
fun PrimaryButton(title: String, modifier: Modifier = Modifier, enabled: Boolean = true, onClick: () -> Unit) {
    val c = LocalSpend.current
    Button(onClick, modifier.heightIn(min = 52.dp), enabled = enabled, shape = CircleShape,
        colors = ButtonDefaults.buttonColors(containerColor = c.control, contentColor = c.onControl)) {
        Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
    }
}

@Composable
fun SecondaryButton(title: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val c = LocalSpend.current
    Button(onClick, modifier.heightIn(min = 48.dp), shape = CircleShape,
        colors = ButtonDefaults.buttonColors(containerColor = c.raised, contentColor = c.ink)) {
        Text(title, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
    }
}

/** Шапка страницы раздела: круглая кнопка «Назад», заголовок, действия справа. */
@Composable
fun PageTop(title: String, onBack: (() -> Unit)?, actions: @Composable RowScope.() -> Unit = {}) {
    val c = LocalSpend.current
    Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = DS.s12, vertical = DS.s8), verticalAlignment = Alignment.CenterVertically) {
        if (onBack != null) {
            Box(Modifier.size(44.dp).clip(CircleShape).background(c.card.copy(alpha = if (c.dark) 0.6f else 0.85f)).clickable(role = Role.Button, onClick = onBack),
                contentAlignment = Alignment.Center) {
                Icon(Icons.AutoMirrored.Rounded.ArrowBack, stringResource(R.string.a11y_back), tint = c.ink)
            }
        } else Spacer(Modifier.size(44.dp))
        Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f).semantics { heading() },
            textAlign = androidx.compose.ui.text.style.TextAlign.Center, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Row(Modifier.widthIn(min = 44.dp), horizontalArrangement = Arrangement.End, content = actions)
    }
}

/** Полоска прогресса. */
@Composable
fun Bar(progress: Double, tint: Color, modifier: Modifier = Modifier, height: Dp = 6.dp) {
    val c = LocalSpend.current
    Box(modifier.fillMaxWidth().height(height).clip(CircleShape).background(c.raised)) {
        Box(Modifier.fillMaxWidth(progress.toFloat().coerceIn(0f, 1f)).fillMaxHeight().clip(CircleShape).background(tint))
    }
}

@Composable
fun SettingRow(icon: ImageVector, tint: Color, title: String, value: String? = null, onClick: () -> Unit) {
    val c = LocalSpend.current
    Row(Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = onClick).heightIn(min = 52.dp).padding(horizontal = DS.s16), verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(30.dp).clip(RoundedCornerShape(9.dp)).background(tint), contentAlignment = Alignment.Center) {
            Icon(icon, null, tint = Color.White, modifier = Modifier.size(18.dp))
        }
        Spacer(Modifier.width(DS.s12))
        Text(title, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f))
        value?.let { Text(it, style = MaterialTheme.typography.bodyMedium, color = c.secondary, maxLines = 1) }
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = c.tertiary)
    }
}
