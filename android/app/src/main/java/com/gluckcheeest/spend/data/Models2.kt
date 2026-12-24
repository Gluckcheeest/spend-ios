package com.gluckcheeest.spend.data

import kotlinx.serialization.Serializable
import java.util.UUID

/** Остальные разделы — те же сущности, что в iOS-версии. */

@Serializable
data class Trip(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val flag: String = "✈️",
    val currency: String,
    val budget: Double? = null,
    val start: Long,
    val end: Long,
)

/** Отказ от привычки: дни без неё и сэкономленные деньги. */
@Serializable
data class Tracker(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val emoji: String = "🚭",
    val dailyCost: Double,
    val currency: String,
    val start: Long = System.currentTimeMillis(),
    val colorHex: Long = 0x34D399,
)

@Serializable
data class Template(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val amount: Double,
    val currency: String,
    val categoryID: String? = null,
    val accountID: String? = null,
)

/** Правило: если в магазине/заметке есть текст — ставить категорию (или не записывать). */
@Serializable
data class Rule(
    val id: String = UUID.randomUUID().toString(),
    val contains: String,
    val categoryID: String? = null,
    val ignore: Boolean = false,
)

@Serializable
data class WishItem(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val price: Double,
    val currency: String,
    val added: Long = System.currentTimeMillis(),
    val bought: Boolean = false,
)

@Serializable
data class ShopItem(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val price: Double? = null,
    val qty: Int = 1,
    val checked: Boolean = false,
)

@Serializable
data class Warranty(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val shop: String = "",
    val bought: Long,
    val months: Int = 24,
    val price: Double? = null,
    val currency: String = "EUR",
)

@Serializable
data class LoyaltyCard(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val code: String,
    /** EAN_13, CODE_128, QR_CODE. */
    val format: String = "CODE_128",
    val colorHex: Long = 0x60A5FA,
)

@Serializable
enum class AssetKind { deposit, stocks, crypto, property, other }

@Serializable
data class Asset(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val kind: AssetKind = AssetKind.deposit,
    val value: Double,
    val invested: Double? = null,
    val currency: String,
)

/** Цена товара из чека — для «Цен товаров». */
@Serializable
data class PricePoint(
    val item: String,
    val shop: String,
    val price: Double,
    val currency: String,
    val date: Long,
)

/** Семья на этом телефоне: участники, их траты, способ деления. */
@Serializable
data class FamilyState(
    val enabled: Boolean = false,
    val name: String = "",
    val myName: String = "",
    val members: List<String> = emptyList(),
    /** 0 — поровну, 1 — по доходу, 2 — свои доли. */
    val shareMode: Int = 0,
    val incomes: Map<String, Double> = emptyMap(),
    val percents: Map<String, Double> = emptyMap(),
    /** Траты других участников (свои — операции с shared = true). */
    val feed: List<FamilyTxn> = emptyList(),
)

@Serializable
data class FamilyTxn(
    val id: String = UUID.randomUUID().toString(),
    val author: String,
    val title: String,
    val amount: Double,
    val currency: String,
    val categoryID: String? = null,
    val date: Long = System.currentTimeMillis(),
)

@Serializable
data class HistoryEvent(
    val date: Long = System.currentTimeMillis(),
    /** added, edited, deleted. */
    val action: String,
    val title: String,
    val amount: Double? = null,
    val currency: String? = null,
)
