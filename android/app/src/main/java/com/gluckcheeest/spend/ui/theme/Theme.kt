package com.gluckcheeest.spend.ui.theme

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Цвета Spend — те же, что в iOS: чёрный и холодная белая бумага, абрикосовый акцент, цвет у каждого раздела. */
@Immutable
data class SpendColors(
    val dark: Boolean,
    val bg: Color,
    val card: Color,
    val raised: Color,
    val ink: Color,
    val secondary: Color,
    val tertiary: Color,
    val line: Color,
    val accent: Color,
    val accent3: Color,
    val control: Color,
    val onControl: Color,
)

object Palette {
    fun hex(v: Long) = Color(0xFF000000 or v)
    @Composable private fun dyn(dark: Long, light: Long): Color = if (LocalSpend.current.dark) hex(dark) else hex(light)

    val income @Composable get() = dyn(0x34D399, 0x0E9F6E)
    val expense @Composable get() = dyn(0xFF8A80, 0xE0453A)
    val coral @Composable get() = dyn(0xFF7A70, 0xE5484D)
    val amber @Composable get() = dyn(0xFBBF24, 0xE58600)
    val blue @Composable get() = dyn(0x60A5FA, 0x2563EB)
    val sky @Composable get() = dyn(0x38BDF8, 0x0284C7)
    val cyan @Composable get() = dyn(0x22D3EE, 0x0891B2)
    val violet @Composable get() = dyn(0xA78BFA, 0x8B5CF6)
    val indigo @Composable get() = dyn(0x818CF8, 0x6366F1)
    val lime @Composable get() = dyn(0xA3E635, 0x65A30D)
    val magenta @Composable get() = dyn(0xE879F9, 0xC026D3)
    val orange @Composable get() = dyn(0xFB923C, 0xEA580C)
}

val LocalSpend = staticCompositionLocalOf { colors(true, 0xFFB27A) }

/** Сдвиг оттенка, насыщенности и яркости — как в iOS: в светлой абрикос становится коралловым, а не горчичным. */
fun shift(color: Color, hue: Float, sat: Float, bri: Float): Color {
    val hsv = FloatArray(3)
    android.graphics.Color.RGBToHSV((color.red * 255).toInt(), (color.green * 255).toInt(), (color.blue * 255).toInt(), hsv)
    hsv[0] = ((hsv[0] + hue * 360f) % 360f + 360f) % 360f
    hsv[1] = (hsv[1] * sat).coerceIn(0f, 1f)
    hsv[2] = (hsv[2] * bri).coerceIn(0f, 1f)
    return Color(android.graphics.Color.HSVToColor(hsv))
}

fun colors(dark: Boolean, accentHex: Long): SpendColors {
    val a = Palette.hex(accentHex)
    return if (dark) SpendColors(
        dark = true, bg = Color.Black, card = Palette.hex(0x161619), raised = Palette.hex(0x232328),
        ink = Color.White, secondary = Palette.hex(0x9A9AA3), tertiary = Palette.hex(0x5E5E66), line = Color.White.copy(alpha = 0.08f),
        accent = a, accent3 = shift(a, 0.045f, 1.0f, 1.0f), control = Color.White, onControl = Color.Black,
    ) else SpendColors(
        dark = false, bg = Palette.hex(0xF3F4F8), card = Color.White, raised = Palette.hex(0xEBEDF2),
        ink = Palette.hex(0x0F1117), secondary = Palette.hex(0x6B7080), tertiary = Palette.hex(0xA2A7B4), line = Color.Black.copy(alpha = 0.06f),
        accent = shift(a, -0.03f, 1.3f, 0.92f), accent3 = shift(a, -0.06f, 1.1f, 0.98f), control = Palette.hex(0x0F1117), onControl = Color.White,
    )
}

object DS {
    val s4 = 4.dp; val s6 = 6.dp; val s8 = 8.dp; val s10 = 10.dp; val s12 = 12.dp; val s14 = 14.dp
    val s16 = 16.dp; val s20 = 20.dp; val s24 = 24.dp; val s32 = 32.dp
    val radius = 22.dp
}

val Tnum = "tnum"

@Composable
fun SpendTheme(themeSetting: Int = 0, accentHex: Long = 0xFFB27A, content: @Composable () -> Unit) {
    val dark = when (themeSetting) { 1 -> true; 2 -> false; else -> isSystemInDarkTheme() }
    val c = colors(dark, accentHex)
    val scheme = if (dark) darkColorScheme(
        primary = c.control, onPrimary = c.onControl, background = c.bg, surface = c.card, onSurface = c.ink, onBackground = c.ink,
        surfaceVariant = c.raised, onSurfaceVariant = c.secondary, outline = c.line, secondary = c.accent,
    ) else lightColorScheme(
        primary = c.control, onPrimary = c.onControl, background = c.bg, surface = c.card, onSurface = c.ink, onBackground = c.ink,
        surfaceVariant = c.raised, onSurfaceVariant = c.secondary, outline = c.line, secondary = c.accent,
    )
    val base = Typography()
    val type = base.copy(
        headlineLarge = base.headlineLarge.copy(fontWeight = FontWeight.Bold, letterSpacing = (-0.5).sp),
        titleLarge = base.titleLarge.copy(fontWeight = FontWeight.Bold),
        titleMedium = base.titleMedium.copy(fontWeight = FontWeight.SemiBold),
    )
    CompositionLocalProvider(LocalSpend provides c) {
        MaterialTheme(colorScheme = scheme, typography = type) {
            // Текст без явного цвета — цвет чернил темы (иначе Compose берёт чёрный и в тёмной теме).
            CompositionLocalProvider(LocalContentColor provides c.ink, content = content)
        }
    }
}

/**
 * Свет раздела в шапке — как в iOS: цвет раздела заливает верх и тает к середине,
 * яркое ядро справа и холодный второй свет слева. В тёмной теме ярче.
 */
fun Modifier.sectionGlow(tint: Color, dark: Boolean, indigo: Color): Modifier = drawBehind {
    val h = 480.dp.toPx().coerceAtMost(size.height)
    val top = if (dark) 0.38f else 0.26f
    drawRect(
        Brush.verticalGradient(
            0f to tint.copy(alpha = top),
            0.42f to tint.copy(alpha = if (dark) 0.16f else 0.11f),
            0.72f to tint.copy(alpha = if (dark) 0.06f else 0.03f),
            1f to Color.Transparent,
            endY = h,
        ),
        size = androidx.compose.ui.geometry.Size(size.width, h),
    )
    drawRect(
        Brush.radialGradient(
            listOf(tint.copy(alpha = if (dark) 0.42f else 0.30f), Color.Transparent),
            center = Offset(size.width * 0.66f, 0f), radius = size.width * 0.75f,
        ),
        size = androidx.compose.ui.geometry.Size(size.width, h),
        blendMode = if (dark) BlendMode.Plus else BlendMode.SrcOver,
    )
    drawRect(
        Brush.radialGradient(
            listOf(indigo.copy(alpha = if (dark) 0.18f else 0.12f), Color.Transparent),
            center = Offset(size.width * 0.06f, 0f), radius = size.width * 0.55f,
        ),
        size = androidx.compose.ui.geometry.Size(size.width, h),
    )
}

/** Фон страницы раздела: бумага или чёрный + свет раздела. */
@Composable
fun Modifier.backdrop(tint: Color): Modifier {
    val c = LocalSpend.current
    return this.background(c.bg).sectionGlow(tint, c.dark, Palette.indigo)
}

val NumberStyle = TextStyle(fontFeatureSettings = "tnum")
