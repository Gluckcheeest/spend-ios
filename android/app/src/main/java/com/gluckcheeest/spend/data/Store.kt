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

    fun add(t: Txn) = change { it.copy(txns = it.txns + t) }
    fun update(t: Txn) = change { d -> d.copy(txns = d.txns.map { if (it.id == t.id) t else it }) }
    fun delete(t: Txn, message: String) {
        val before = value
        change { d -> d.copy(txns = d.txns.filterNot { it.id == t.id }) }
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
