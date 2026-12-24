package com.gluckcheeest.spend.logic

import com.gluckcheeest.spend.data.DefaultRates
import com.gluckcheeest.spend.data.SpendStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.net.HttpURLConnection
import java.net.URL

/** Курсы ЕЦБ через Frankfurter; валюты вне ЕЦБ (гривна, тенге…) — из open.er-api.com. Как FXService в iOS. */
object FXService {
    private const val EVERY = 12 * 3_600_000L

    /** Слияние: сначала встроенные, поверх — запасной источник, поверх — ЕЦБ. Только известные приложению валюты. */
    fun merge(primary: Map<String, Double>?, secondary: Map<String, Double>?): Map<String, Double>? {
        if (primary == null && secondary == null) return null
        val out = DefaultRates.toMutableMap()
        secondary?.forEach { (k, v) -> if (v > 0 && k in DefaultRates) out[k] = v }
        primary?.forEach { (k, v) -> if (v > 0 && k in DefaultRates) out[k] = v }
        out["EUR"] = 1.0
        return out
    }

    fun parse(json: String): Map<String, Double> =
        Json.parseToJsonElement(json).jsonObject["rates"]!!.jsonObject.mapNotNull { (k, v) -> v.jsonPrimitive.doubleOrNull?.let { k to it } }.toMap()

    private fun load(url: String): Map<String, Double>? = runCatching {
        val c = URL(url).openConnection() as HttpURLConnection
        c.connectTimeout = 15_000; c.readTimeout = 15_000
        try { if (c.responseCode != 200) null else parse(c.inputStream.bufferedReader().readText()) } finally { c.disconnect() }
    }.getOrNull()

    suspend fun refresh(store: SpendStore, force: Boolean = false) {
        val last = store.value.ratesUpdated ?: 0L
        if (!force && System.currentTimeMillis() - last < EVERY) return
        val rates = withContext(Dispatchers.IO) {
            coroutineScope {
                val ecb = async { load("https://api.frankfurter.app/latest?from=EUR") }
                val extra = async { load("https://open.er-api.com/v6/latest/EUR") }
                merge(ecb.await(), extra.await())
            }
        } ?: return
        store.change { it.copy(rates = rates, ratesUpdated = System.currentTimeMillis()) }
    }
}
