package com.gluckcheeest.spend.ui.screens

import android.content.Context
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.*
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import java.time.LocalDate
import kotlin.coroutines.resume

/** Строки текста на картинке, сверху вниз; фрагменты одной высоты склеены в строку. */
suspend fun recognizeLines(bmp: Bitmap): List<String> = suspendCancellableCoroutine { cont ->
    TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS).process(InputImage.fromBitmap(bmp, 0))
        .addOnSuccessListener { text ->
            val parts = text.textBlocks.flatMap { it.lines }.mapNotNull { l -> l.boundingBox?.let { l.text to it } }.sortedBy { it.second.centerY() }
            val out = mutableListOf<String>(); var cur = mutableListOf<Pair<String, android.graphics.Rect>>()
            for (p in parts) {
                val last = cur.lastOrNull()
                if (last != null && kotlin.math.abs(last.second.centerY() - p.second.centerY()) < maxOf(last.second.height(), p.second.height()) * 0.6) cur.add(p)
                else { if (cur.isNotEmpty()) out += cur.sortedBy { it.second.left }.joinToString(" ") { it.first }; cur = mutableListOf(p) }
            }
            if (cur.isNotEmpty()) out += cur.sortedBy { it.second.left }.joinToString(" ") { it.first }
            cont.resume(out)
        }
        .addOnFailureListener { cont.resume(emptyList()) }
}

/** Картинки из файла: все страницы PDF (до 10) или само изображение. */
fun bitmapsFrom(ctx: Context, uri: Uri): List<Bitmap> = runCatching {
    val type = ctx.contentResolver.getType(uri) ?: ""
    if (type == "application/pdf" || uri.toString().endsWith(".pdf", true)) {
        ctx.contentResolver.openFileDescriptor(uri, "r")!!.use { fd ->
            PdfRenderer(fd).use { pdf ->
                (0 until minOf(pdf.pageCount, 10)).map { i ->
                    pdf.openPage(i).use { page ->
                        val bmp = Bitmap.createBitmap(page.width * 2, page.height * 2, Bitmap.Config.ARGB_8888)
                        bmp.eraseColor(android.graphics.Color.WHITE)
                        page.render(bmp, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                        bmp
                    }
                }
            }
        }
    } else listOfNotNull(loadBitmap(ctx, uri))
}.getOrDefault(emptyList())

fun loadBitmap(ctx: Context, uri: Uri): Bitmap? = runCatching {
    if (Build.VERSION.SDK_INT >= 28) ImageDecoder.decodeBitmap(ImageDecoder.createSource(ctx.contentResolver, uri)) { dec, _, _ -> dec.isMutableRequired = true; dec.allocator = ImageDecoder.ALLOCATOR_SOFTWARE }
    else @Suppress("DEPRECATION") MediaStore.Images.Media.getBitmap(ctx.contentResolver, uri)
}.getOrNull()

/**
 * Скан: камера, несколько фото или файл (PDF целиком). Одно фото чека — сумма и позиции.
 * Выписка, снимок банка или несколько чеков — список операций по дням с галочками и категориями.
 */
@Composable
fun ScanScreen(store: SpendStore, onBack: () -> Unit, demoLines: List<String>? = null, start: String? = null, demoStatement: List<String>? = null, demoProcessing: Boolean = false) {
    val ctx = LocalContext.current
    val c = LocalSpend.current
    val scope = rememberCoroutineScope()
    var result by remember { mutableStateOf(demoLines?.let { ReceiptParser.parse(it) }) }
    var rows by remember { mutableStateOf(demoStatement?.let { ScanRows.make(StatementParser.parse(it, categories = store.value.categories.map { c -> c.name }), store.value) } ?: emptyList()) }
    var sources by remember { mutableIntStateOf(if (demoStatement != null) 2 else 0) }
    var busy by remember { mutableStateOf(demoProcessing) }
    var preview by remember { mutableStateOf<Bitmap?>(null) }
    var failed by remember { mutableStateOf(false) }
    var total by remember { mutableStateOf("") }
    var merchant by remember { mutableStateOf("") }
    LaunchedEffect(result) { result?.let { r -> total = r.total?.let { "%.2f".format(it) } ?: ""; merchant = r.merchant ?: "" } }

    fun process(list: List<Bitmap>) {
        if (list.isEmpty()) { failed = true; return }
        busy = true; failed = false; result = null; rows = emptyList(); preview = list.first(); sources = list.size
        scope.launch {
            val started = System.currentTimeMillis()
            val d = store.value
            var receipt: ReceiptParser.Result? = null
            val found = mutableListOf<ScanRow>()
            for (bmp in list) {
                val lines = recognizeLines(bmp)
                val st = withContext(Dispatchers.Default) { StatementParser.parse(lines, categories = d.categories.map { it.name }) }
                if (StatementParser.looksLikeStatement(lines, st)) found += ScanRows.make(st, d)
                else {
                    val r = ReceiptParser.parse(lines)
                    if (list.size == 1) receipt = r else ScanRows.make(r, d)?.let { found += it }
                }
            }
            delay((1500 - (System.currentTimeMillis() - started)).coerceAtLeast(0))
            busy = false
            when {
                found.isNotEmpty() -> rows = found
                receipt?.total != null -> result = receipt
                else -> failed = true
            }
        }
    }

    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicturePreview()) { b -> b?.let { process(listOf(it)) } }
    val gallery = rememberLauncherForActivityResult(ActivityResultContracts.PickMultipleVisualMedia(10)) { uris ->
        if (uris.isNotEmpty()) scope.launch { process(withContext(Dispatchers.IO) { uris.mapNotNull { loadBitmap(ctx, it) } }) }
    }
    val files = rememberLauncherForActivityResult(ActivityResultContracts.OpenMultipleDocuments()) { uris ->
        if (uris.isNotEmpty()) scope.launch { process(withContext(Dispatchers.IO) { uris.take(10).flatMap { bitmapsFrom(ctx, it) }.take(12) }) }
    }
    LaunchedEffect(start) {
        when (start) {
            "camera" -> camera.launch(null)
            "photos" -> gallery.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
            "file" -> files.launch(arrayOf("application/pdf", "image/*"))
        }
    }
    val saved = stringResource(R.string.recorded)

    Page(if (rows.isNotEmpty()) stringResource(R.string.scan_found_title) else stringResource(R.string.scan_receipt), Palette.blue, onBack) {
        val r = result
        when {
            busy -> ScanProcessing(preview, sources)
            rows.isNotEmpty() -> ScanRowsList(store, rows, sources, { rows = it }) { list ->
                val d = store.value
                list.forEach { row ->
                    store.add(Txn(kind = if (row.income) TxKind.income else TxKind.expense, amount = row.amount, currency = row.currency, accountID = d.defaultAccount?.id,
                        merchant = row.merchant, categoryID = row.categoryID ?: if (row.income) "in.other" else "other",
                        date = row.date?.let { it.startMillis() + 12 * 3_600_000L } ?: System.currentTimeMillis(), source = "scan"))
                }
                store.show("$saved: ${list.size}")
                onBack()
            }
            r == null -> {
                Box(Modifier.fillMaxWidth().height(260.dp).border(2.dp, c.tertiary, RoundedCornerShape(28.dp)), contentAlignment = Alignment.Center) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(DS.s24)) {
                        Icon(Icons.Rounded.DocumentScanner, null, tint = Palette.blue, modifier = Modifier.size(48.dp))
                        Spacer(Modifier.height(DS.s12))
                        Text(stringResource(R.string.scan_title2), fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleMedium, textAlign = TextAlign.Center)
                        Text(stringResource(R.string.scan_sub2), color = c.secondary, textAlign = TextAlign.Center)
                        if (failed) Text(stringResource(R.string.scan_failed), color = Palette.coral, textAlign = TextAlign.Center)
                    }
                }
                PrimaryButton(stringResource(R.string.take_photo), Modifier.fillMaxWidth()) { camera.launch(null) }
                SecondaryButton(stringResource(R.string.choose_photo), Modifier.fillMaxWidth()) { gallery.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
                SecondaryButton(stringResource(R.string.scan_file), Modifier.fillMaxWidth()) { files.launch(arrayOf("application/pdf", "image/*")) }
            }
            else -> {
                SpendCard(tint = Palette.blue) {
                    CardHeader(Icons.Rounded.Receipt, stringResource(R.string.receipt), Palette.blue)
                    OutlinedTextField(merchant, { merchant = it }, Modifier.fillMaxWidth(), singleLine = true, label = { Text(stringResource(R.string.shop)) })
                    Spacer(Modifier.height(DS.s8))
                    OutlinedTextField(total, { total = it }, Modifier.fillMaxWidth(), singleLine = true, label = { Text(stringResource(R.string.total)) })
                    r.date?.let { Text(it.dateLabel(), color = c.secondary, modifier = Modifier.padding(top = DS.s8)) }
                    r.discount?.let { Text(stringResource(R.string.discount_saved, Money.format(it, store.value.settings.baseCurrency)), color = Palette.income, fontWeight = FontWeight.SemiBold) }
                }
                if (r.items.isNotEmpty()) SpendCard {
                    CardHeader(Icons.Rounded.FormatListBulleted, stringResource(R.string.receipt_items), Palette.blue)
                    r.items.forEach { i -> Row(Modifier.padding(vertical = 4.dp)) { Text(i.name, Modifier.weight(1f)); Text(Money.format(i.amount, store.value.settings.baseCurrency), style = NumberStyle) } }
                }
                PrimaryButton(stringResource(R.string.record), Modifier.fillMaxWidth(), enabled = AmountParser.parse(total) != null) {
                    val d = store.value
                    val amount = AmountParser.parse(total) ?: return@PrimaryButton
                    val shop = merchant.trim()
                    store.add(Txn(amount = amount, currency = d.settings.baseCurrency, accountID = d.defaultAccount?.id, merchant = shop,
                        categoryID = Keywords.category(shop) ?: "food.super", date = r.date ?: System.currentTimeMillis(), source = "receipt"))
                    if (r.items.isNotEmpty()) store.change { dd -> dd.copy(prices = (dd.prices + r.items.map { PricePoint(it.name, shop, it.amount, d.settings.baseCurrency, r.date ?: System.currentTimeMillis()) }).takeLast(2000)) }
                    store.show(saved + ": " + Money.format(amount, d.settings.baseCurrency))
                    onBack()
                }
                SecondaryButton(stringResource(R.string.scan_again), Modifier.fillMaxWidth()) { result = null }
            }
        }
    }
}

/** Превью в рамке, по которой бежит свет; под ним — что сейчас делаем. */
@Composable
private fun ScanProcessing(preview: Bitmap?, count: Int) {
    val c = LocalSpend.current
    val spin by rememberInfiniteTransition(label = "scan").animateFloat(0f, 360f, infiniteRepeatable(tween(2400, easing = LinearEasing)), label = "spin")
    var step by remember { mutableIntStateOf(0) }
    LaunchedEffect(Unit) { while (step < 2) { delay(1100); step++ } }
    val steps = listOf(stringResource(R.string.scan_step1), stringResource(R.string.scan_step2), stringResource(R.string.scan_step3))
    val glow = Brush.sweepGradient(listOf(c.accent, Palette.sky, Palette.violet, c.accent))
    Column(Modifier.fillMaxWidth().padding(vertical = DS.s24), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(Modifier.size(220.dp), contentAlignment = Alignment.Center) {
            Box(Modifier.size(176.dp).rotate(spin).blur(22.dp).alpha(0.6f).clip(RoundedCornerShape(34.dp)).background(glow))
            Box(Modifier.size(150.dp).clip(RoundedCornerShape(30.dp)).background(c.card)) {
                preview?.let { Image(it.asImageBitmap(), null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop) }
                    ?: Icon(Icons.Rounded.DocumentScanner, null, tint = c.tertiary, modifier = Modifier.size(54.dp).align(Alignment.Center))
            }
            Box(Modifier.size(150.dp).border(3.dp, Brush.sweepGradient(listOf(Color.White, Palette.sky, Color.Transparent, Color.Transparent, Color.White)), RoundedCornerShape(30.dp)).rotate(0f))
            if (count > 1) Box(Modifier.align(Alignment.TopEnd).padding(14.dp).size(28.dp).clip(CircleShape).background(c.control), contentAlignment = Alignment.Center) {
                Text("$count", color = c.onControl, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.labelMedium)
            }
        }
        Text(steps[step], fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleMedium)
        Text(stringResource(R.string.scan_private), color = c.secondary, textAlign = TextAlign.Center, style = MaterialTheme.typography.bodySmall, modifier = Modifier.padding(top = DS.s6))
    }
}

/** Найденные операции по дням: галочка, категория касанием, «уже записано» снято заранее. */
@Composable
private fun ScanRowsList(store: SpendStore, rows: List<ScanRow>, sources: Int, update: (List<ScanRow>) -> Unit, save: (List<ScanRow>) -> Unit) {
    val d by store.data.collectAsState()
    val c = LocalSpend.current
    var picking by remember { mutableStateOf<String?>(null) }
    val chosen = rows.filter { it.on }
    Text(stringResource(R.string.scan_found_n, rows.size), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
    Text(if (sources > 1) stringResource(R.string.scan_found_sub_files, sources) else stringResource(R.string.scan_found_sub), color = c.secondary)
    if (rows.any { it.duplicate }) Text(stringResource(R.string.scan_dups), color = Palette.amber, fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.bodySmall)
    rows.groupBy { it.date }.toSortedMap(compareByDescending<LocalDate?> { it ?: LocalDate.MIN }).forEach { (day, list) ->
        SpendCard(padding = DS.s12) {
            Row(Modifier.padding(bottom = 4.dp)) {
                Text(day?.let { it.startMillis().dateLabel() } ?: stringResource(R.string.scan_no_date), Modifier.weight(1f), color = c.secondary, fontWeight = FontWeight.SemiBold)
                val sum = list.filter { it.on }.sumOf { if (it.income) it.amount else -it.amount }
                if (sum != 0.0) Text(Money.format(sum, list.first().currency), color = c.secondary, style = MaterialTheme.typography.bodySmall.merge(NumberStyle))
            }
            list.forEach { r ->
                val cat = d.category(r.categoryID)
                Row(Modifier.fillMaxWidth().alpha(if (r.on) 1f else 0.55f).padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Checkbox(r.on, { on -> update(rows.map { if (it.id == r.id) it.copy(on = on) else it }) })
                    Row(Modifier.weight(1f).clip(RoundedCornerShape(12.dp)).clickable { picking = r.id }, verticalAlignment = Alignment.CenterVertically) {
                        CategoryIcon(cat, 34.dp)
                        Spacer(Modifier.width(DS.s10))
                        Column(Modifier.weight(1f)) {
                            Text(r.merchant, fontWeight = FontWeight.SemiBold, maxLines = 1)
                            Text(cat?.name ?: stringResource(R.string.scan_pick_category), color = if (cat == null) Palette.amber else c.secondary, style = MaterialTheme.typography.bodySmall, maxLines = 1)
                        }
                        Column(horizontalAlignment = Alignment.End) {
                            Text((if (r.income) "+" else "−") + Money.format(r.amount, r.currency), fontWeight = FontWeight.SemiBold, color = if (r.income) Palette.income else c.ink, style = NumberStyle)
                            if (r.duplicate) Text(stringResource(R.string.scan_already), color = Palette.amber, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            }
        }
    }
    PrimaryButton(stringResource(R.string.scan_save_n, chosen.size, Money.format(chosen.sumOf { if (it.income) it.amount else -it.amount }, chosen.firstOrNull()?.currency ?: d.settings.baseCurrency)),
        Modifier.fillMaxWidth(), enabled = chosen.isNotEmpty()) { save(chosen) }

    picking?.let { id ->
        val row = rows.firstOrNull { it.id == id }
        val kind = if (row?.income == true) TxKind.income else TxKind.expense
        AlertDialog({ picking = null }, title = { Text(stringResource(R.string.category)) }, text = {
            Column(Modifier.heightIn(max = 420.dp).verticalScrollCompat()) {
                d.categories.filter { it.kind == kind }.sortedWith(compareBy({ it.parentID ?: it.id }, { it.parentID != null }, { it.order })).forEach { k ->
                    Row(Modifier.fillMaxWidth().clickable { update(rows.map { if (it.id == id) it.copy(categoryID = k.id) else it }); picking = null }
                        .padding(vertical = 6.dp, horizontal = if (k.parentID != null) 16.dp else 0.dp), verticalAlignment = Alignment.CenterVertically) {
                        CategoryIcon(k, 30.dp); Spacer(Modifier.width(DS.s10)); Text(k.name)
                    }
                }
            }
        }, confirmButton = { TextButton({ picking = null }) { Text(stringResource(R.string.cancel)) } })
    }
}

@Composable
private fun Modifier.verticalScrollCompat(): Modifier = this.then(Modifier.verticalScroll(rememberScrollState()))
