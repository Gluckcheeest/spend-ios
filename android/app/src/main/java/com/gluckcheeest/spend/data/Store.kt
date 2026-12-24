package com.gluckcheeest.spend.data

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.serialization.json.Json
import java.io.File

/** Хранилище: одно состояние на всё приложение, JSON-файл в личной папке приложения. */
class SpendStore private constructor(private val file: File?, initial: AppData) {
    private val _data = MutableStateFlow(initial)
    val data: StateFlow<AppData> = _data.asStateFlow()

    /** Короткое сообщение внизу экрана с действием «Отменить». */
    data class Toast(val text: String, val undo: AppData? = null)
    private val _toast = MutableStateFlow<Toast?>(null)
    val toast: StateFlow<Toast?> = _toast.asStateFlow()

    val value: AppData get() = _data.value

    fun change(block: (AppData) -> AppData) {
        _data.value = block(_data.value)
        save()
    }

    fun settings(block: (AppSettings) -> AppSettings) = change { it.copy(settings = block(it.settings)) }

    fun show(text: String, undo: AppData? = null) { _toast.value = Toast(text, undo) }
    fun hideToast() { _toast.value = null }
    fun undo() { _toast.value?.undo?.let { _data.value = it; save() }; _toast.value = null }

    // MARK: Операции

    /** Запись: правила (категория или «не записывать»), активная поездка, журнал. */
    fun add(t: Txn) = change { d ->
        val text = (t.merchant + " " + t.note).lowercase()
        val rule = d.rules.firstOrNull { it.contains.isNotBlank() && text.contains(it.contains.lowercase()) }
        if (rule?.ignore == true) return@change d
        var x = t
        if (rule?.categoryID != null && (t.categoryID == null || t.categoryID == "other")) x = x.copy(categoryID = rule.categoryID)
        val trip = d.trips.firstOrNull { it.id == d.settings.activeTripID && t.date in it.start..it.end }
        if (trip != null && x.tripID == null && x.kind == TxKind.expense) x = x.copy(tripID = trip.id)
        d.copy(txns = d.txns + x, history = (listOf(HistoryEvent(action = "added", title = x.title.ifBlank { d.categories.firstOrNull { it.id == x.categoryID }?.name ?: "" }, amount = x.amount, currency = x.currency)) + d.history).take(300))
    }
    fun update(t: Txn) = change { d ->
        d.copy(txns = d.txns.map { if (it.id == t.id) t else it },
            history = (listOf(HistoryEvent(action = "edited", title = t.title, amount = t.amount, currency = t.currency)) + d.history).take(300))
    }
    fun delete(t: Txn, message: String) {
        val before = value
        change { d -> d.copy(txns = d.txns.filterNot { it.id == t.id },
            history = (listOf(HistoryEvent(action = "deleted", title = t.title, amount = t.amount, currency = t.currency)) + d.history).take(300)) }
        show(message, before)
    }

    fun save() {
        val f = file ?: return
        runCatching { f.writeText(json.encodeToString(AppData.serializer(), _data.value)) }
    }

    companion object {
        val json = Json { ignoreUnknownKeys = true; encodeDefaults = false; explicitNulls = false }

        @Volatile private var shared: SpendStore? = null

        fun get(ctx: Context): SpendStore = shared ?: synchronized(this) {
            shared ?: create(ctx.applicationContext).also { shared = it }
        }

        private fun create(ctx: Context): SpendStore {
            val f = File(ctx.filesDir, "spend.json")
            val loaded = runCatching { json.decodeFromString(AppData.serializer(), f.readText()) }.getOrNull()
            return SpendStore(f, loaded ?: Defaults.fresh(ctx))
        }

        /** Хранилище в памяти — для превью, снимков и тестов. */
        fun memory(data: AppData): SpendStore = SpendStore(null, data)

        /** Подменить общее хранилище (демо-режим и снимки). */
        fun install(store: SpendStore) { shared = store }
    }
}
