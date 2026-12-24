package com.gluckcheeest.spend

import android.os.Bundle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.appcompat.app.AppCompatActivity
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
    }
}
