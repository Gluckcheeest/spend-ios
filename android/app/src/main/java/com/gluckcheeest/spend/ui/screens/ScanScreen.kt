package com.gluckcheeest.spend.ui.screens

import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.gluckcheeest.spend.R
import com.gluckcheeest.spend.data.*
import com.gluckcheeest.spend.logic.*
import com.gluckcheeest.spend.ui.components.*
import com.gluckcheeest.spend.ui.theme.*
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions

/** Скан чека: фото или картинка → распознавание на телефоне → итог, магазин, дата, позиции, скидка. */
@Composable
fun ScanScreen(store: SpendStore, onBack: () -> Unit, demoLines: List<String>? = null) {
    val ctx = LocalContext.current
    val c = LocalSpend.current
    var result by remember { mutableStateOf(demoLines?.let { ReceiptParser.parse(it) }) }
    var busy by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    var total by remember { mutableStateOf("") }
    var merchant by remember { mutableStateOf("") }
    LaunchedEffect(result) { result?.let { r -> total = r.total?.let { "%.2f".format(it) } ?: ""; merchant = r.merchant ?: "" } }

    fun recognize(bmp: Bitmap) {
        busy = true; failed = false
        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS).process(InputImage.fromBitmap(bmp, 0))
            .addOnSuccessListener { text ->
                val lines = text.textBlocks.flatMap { b -> b.lines.sortedBy { it.boundingBox?.top ?: 0 } }.sortedBy { it.boundingBox?.top ?: 0 }.map { it.text }
                result = ReceiptParser.parse(lines); busy = false; failed = result?.total == null
            }
            .addOnFailureListener { busy = false; failed = true }
    }
    fun load(uri: Uri): Bitmap? = runCatching {
        if (Build.VERSION.SDK_INT >= 28) ImageDecoder.decodeBitmap(ImageDecoder.createSource(ctx.contentResolver, uri)) { dec, _, _ -> dec.isMutableRequired = true }
        else @Suppress("DEPRECATION") MediaStore.Images.Media.getBitmap(ctx.contentResolver, uri)
    }.getOrNull()

    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicturePreview()) { b -> b?.let { recognize(it) } }
    val gallery = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { u -> u?.let { load(it) }?.let { recognize(it) } }
    val saved = stringResource(R.string.recorded)

    Page(stringResource(R.string.scan_receipt), Palette.blue, onBack) {
        val r = result
        if (r == null) {
            Box(Modifier.fillMaxWidth().height(260.dp).border(2.dp, c.tertiary, RoundedCornerShape(28.dp)), contentAlignment = Alignment.Center) {
                Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(DS.s24)) {
                    if (busy) CircularProgressIndicator(color = Palette.blue) else Icon(Icons.Rounded.DocumentScanner, null, tint = Palette.blue, modifier = Modifier.size(48.dp))
                    Spacer(Modifier.height(DS.s12))
                    Text(stringResource(R.string.scan_title), fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleMedium)
                    Text(stringResource(R.string.scan_sub), color = c.secondary, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                    if (failed) Text(stringResource(R.string.scan_failed), color = Palette.coral)
                }
            }
            PrimaryButton(stringResource(R.string.take_photo), Modifier.fillMaxWidth()) { camera.launch(null) }
            SecondaryButton(stringResource(R.string.choose_photo), Modifier.fillMaxWidth()) { gallery.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
        } else {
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
