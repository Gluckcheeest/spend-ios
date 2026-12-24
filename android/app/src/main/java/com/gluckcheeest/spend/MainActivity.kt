package com.gluckcheeest.spend

import android.os.Bundle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import com.gluckcheeest.spend.logic.FXService
import kotlinx.coroutines.launch
import com.gluckcheeest.spend.data.SpendStore
import com.gluckcheeest.spend.ui.SpendApp

/** AppCompatActivity — для смены языка внутри приложения (AppCompatDelegate.setApplicationLocales). */
class MainActivity : AppCompatActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val store = SpendStore.get(this)
        // spend://add — сразу ввод траты (виджет «Быстрая трата»).
        val add = intent?.data?.host == "add"
        setContent { SpendApp(store, startEntry = add) }
        // Курсы раз в 12 часов, как в iOS; без сети остаются прежние.
        lifecycleScope.launch { FXService.refresh(store) }
    }
}
