package com.gluckcheeest.spend.data

import kotlinx.serialization.Serializable
import java.util.UUID

/** Модель данных Spend для Android. Поля и идентификаторы категорий совпадают с iOS-версией. */

@Serializable
enum class TxKind { expense, income, transfer }

@Serializable
enum class AccountKind { card, cash, savings, credit, other }

@Serializable
data class Txn(
    val id: String = UUID.randomUUID().toString(),
    val kind: TxKind = TxKind.expense,
    val amount: Double,
    val currency: String,
    val accountID: String? = null,
    val toAccountID: String? = null,
    val toAmount: Double? = null,
    val categoryID: String? = null,
    val note: String = "",
    val merchant: String = "",
    val tags: List<String> = emptyList(),
    val date: Long = System.currentTimeMillis(),
    val excluded: Boolean = false,
    val petIDs: List<String> = emptyList(),
    /** Поездка, к которой относится трата. */
    val tripID: String? = null,
    /** Общая трата семьи. */
    val shared: Boolean = false,
    /** Откуда запись: вручную, фразой, чек, шаблон, SMS банка, импорт. */
    val source: String = "manual",
) {
    /** Заголовок строки: магазин, иначе заметка. */
    val title: String get() = merchant.ifBlank { note }
}

@Serializable
data class Account(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val kind: AccountKind = AccountKind.card,
    val currency: String,
    val colorHex: Long = 0x60A5FA,
    val initialBalance: Double = 0.0,
    val isDefault: Boolean = false,
    val archived: Boolean = false,
)

@Serializable
data class SpendCategory(
    val id: String,
    val name: String,
    val icon: String,
    val colorHex: Long,
    val parentID: String? = null,
    val kind: TxKind = TxKind.expense,
    val order: Int = 0,
    val hidden: Boolean = false,
)

@Serializable
data class RecurringPayment(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val amount: Double,
    val currency: String,
    val categoryID: String? = "bills.subs",
    val accountID: String? = null,
    /** Следующее списание. */
    val nextDate: Long,
    /** Период в месяцах: 1 — каждый месяц, 12 — раз в год. */
    val months: Int = 1,
    val colorHex: Long = 0xF472B6,
    val variable: Boolean = false,
    val active: Boolean = true,
)

@Serializable
data class Goal(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val target: Double,
    val saved: Double = 0.0,
    val currency: String,
    val icon: String = "target",
    val colorHex: Long = 0x34D399,
    val deadline: Long? = null,
    /** Пополнения и снятия; saved — их сумма (поле сохранено для старых данных). */
    val steps: List<GoalStep> = emptyList(),
    /** Когда цель завершили удержанием кнопки; null — копим дальше. */
    val completedAt: Long? = null,
    val createdAt: Long = System.currentTimeMillis(),
) {
    val progress: Double get() = if (target > 0) (saved / target).coerceIn(0.0, 1.0) else 0.0
    val isReached: Boolean get() = target > 0 && saved >= target - 0.005
}

@Serializable
data class GoalStep(val amount: Double, val date: Long = System.currentTimeMillis())

@Serializable
data class Debt(
    val id: String = UUID.randomUUID().toString(),
    val person: String,
    val iOwe: Boolean,
    val amount: Double,
    val currency: String,
    val note: String = "",
    val date: Long = System.currentTimeMillis(),
    val due: Long? = null,
    val settled: Boolean = false,
)

@Serializable
enum class PetSpecies { dog, cat, bird, rodent, fish, reptile, other }

@Serializable
data class Pet(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val species: PetSpecies = PetSpecies.dog,
    val colorHex: Long? = null,
    val archived: Boolean = false,
) {
    val face: String get() = when (species) {
        PetSpecies.dog -> "🐕"; PetSpecies.cat -> "🐈"; PetSpecies.bird -> "🦜"
        PetSpecies.rodent -> "🐹"; PetSpecies.fish -> "🐠"; PetSpecies.reptile -> "🦎"; PetSpecies.other -> "🐾"
    }
}

/** Тема: 0 — как в системе, 1 — тёмная, 2 — светлая. */
@Serializable
data class AppSettings(
    val baseCurrency: String = "EUR",
    val monthlyBudget: Double? = null,
    val userName: String = "",
    val theme: Int = 0,
    val accentHex: Long = 0xFFB27A,
    val hideAmounts: Boolean = false,
    val categoryLimits: Map<String, Double> = emptyMap(),
    val onboarded: Boolean = false,
    /** Начало месяца бюджета (1–28). */
    val monthStartDay: Int = 1,
    /** Перенос остатка бюджета на следующий месяц. */
    val rollover: Boolean = false,
    /** Стоимость часа работы — цена покупок в часах. */
    val hourlyRate: Double? = null,
    /** Активная поездка: траты сами попадают в неё. */
    val activeTripID: String? = null,
    /** Бизнес: налог в процентах и тег операций. */
    val businessTax: Double = 10.0,
    val businessTag: String = "",
)

@Serializable
data class AppData(
    val accounts: List<Account> = emptyList(),
    val categories: List<SpendCategory> = emptyList(),
    val txns: List<Txn> = emptyList(),
    val recurring: List<RecurringPayment> = emptyList(),
    val goals: List<Goal> = emptyList(),
    val debts: List<Debt> = emptyList(),
    val pets: List<Pet> = emptyList(),
    val settings: AppSettings = AppSettings(),
    /** Курсы к евро: 1 EUR = rates[code]. */
    val rates: Map<String, Double> = DefaultRates,
    /** Когда курсы последний раз обновлены из сети; null — встроенные. */
    val ratesUpdated: Long? = null,
    val trips: List<Trip> = emptyList(),
    val trackers: List<Tracker> = emptyList(),
    val templates: List<Template> = emptyList(),
    val rules: List<Rule> = emptyList(),
    val wishlist: List<WishItem> = emptyList(),
    val shopping: List<ShopItem> = emptyList(),
    val warranties: List<Warranty> = emptyList(),
    val loyalty: List<LoyaltyCard> = emptyList(),
    val assets: List<Asset> = emptyList(),
    val prices: List<PricePoint> = emptyList(),
    val family: FamilyState = FamilyState(),
    val history: List<HistoryEvent> = emptyList(),
)

val DefaultRates = mapOf(
    "EUR" to 1.0, "USD" to 1.08, "GBP" to 0.85, "RON" to 4.97, "UAH" to 44.5,
    "KZT" to 560.0, "RUB" to 98.0, "PLN" to 4.3, "CHF" to 0.95, "TRY" to 37.0,
)
