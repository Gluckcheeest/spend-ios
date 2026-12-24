package com.gluckcheeest.spend.data

import android.content.Context
import com.gluckcheeest.spend.R

/** Стандартные категории — те же id, цвета и порядок, что в iOS-версии. */
object Defaults {
    private data class C(val id: String, val name: Int, val icon: String, val color: Long, val parent: String? = null, val kind: TxKind = TxKind.expense, val order: Int)

    private val list = listOf(
        C("food", R.string.cat_food, "cart", 0x4ADE80, order = 0),
        C("food.super", R.string.cat_food_super, "basket", 0x4ADE80, "food", order = 0),
        C("food.market", R.string.cat_food_market, "carrot", 0x4ADE80, "food", order = 1),
        C("cafe", R.string.cat_cafe, "fork", 0xFB923C, order = 1),
        C("cafe.coffee", R.string.cat_cafe_coffee, "coffee", 0xFB923C, "cafe", order = 0),
        C("cafe.bar", R.string.cat_cafe_bar, "wine", 0xFB923C, "cafe", order = 1),
        C("cafe.delivery", R.string.cat_cafe_delivery, "delivery", 0xFB923C, "cafe", order = 2),
        C("transport", R.string.cat_transport, "car", 0x60A5FA, order = 2),
        C("transport.taxi", R.string.cat_transport_taxi, "taxi", 0x60A5FA, "transport", order = 0),
        C("transport.fuel", R.string.cat_transport_fuel, "fuel", 0x60A5FA, "transport", order = 1),
        C("transport.public", R.string.cat_transport_public, "bus", 0x60A5FA, "transport", order = 2),
        C("home", R.string.cat_home, "home", 0xA78BFA, order = 3),
        C("home.rent", R.string.cat_home_rent, "key", 0xA78BFA, "home", order = 0),
        C("home.utilities", R.string.cat_home_utilities, "bolt", 0xA78BFA, "home", order = 1),
        C("bills", R.string.cat_bills, "antenna", 0xF472B6, order = 4),
        C("bills.phone", R.string.cat_bills_phone, "wifi", 0xF472B6, "bills", order = 0),
        C("bills.subs", R.string.cat_bills_subs, "play", 0xF472B6, "bills", order = 1),
        C("shopping", R.string.cat_shopping, "bag", 0xFBBF24, order = 5),
        C("shopping.clothes", R.string.cat_shopping_clothes, "shirt", 0xFBBF24, "shopping", order = 0),
        C("shopping.tech", R.string.cat_shopping_tech, "computer", 0xFBBF24, "shopping", order = 1),
        C("health", R.string.cat_health, "heart", 0xFB7185, order = 6),
        C("health.pharmacy", R.string.cat_health_pharmacy, "pills", 0xFB7185, "health", order = 0),
        C("health.sport", R.string.cat_health_sport, "run", 0xFB7185, "health", order = 1),
        C("fun", R.string.cat_fun, "game", 0xE879F9, order = 7),
        C("travel", R.string.cat_travel, "plane", 0x22D3EE, order = 8),
        C("edu", R.string.cat_edu, "school", 0x818CF8, order = 9),
        C("gifts", R.string.cat_gifts, "gift", 0xFF6B5E, order = 10),
        C("pets", R.string.cat_pets, "paw", 0xD6A36A, order = 11),
        C("kids", R.string.cat_kids, "child", 0x38BDF8, order = 12),
        C("fees", R.string.cat_fees, "percent", 0x94A3B8, order = 13),
        C("other", R.string.cat_other, "grid", 0x94A3B8, order = 14),
        C("in.salary", R.string.cat_in_salary, "cash", 0x34D399, kind = TxKind.income, order = 0),
        C("in.freelance", R.string.cat_in_freelance, "work", 0x22D3EE, kind = TxKind.income, order = 1),
        C("in.business", R.string.cat_in_business, "store", 0x60A5FA, kind = TxKind.income, order = 2),
        C("in.gift", R.string.cat_gifts, "gift", 0xF472B6, kind = TxKind.income, order = 3),
        C("in.refund", R.string.cat_in_refund, "undo", 0xFBBF24, kind = TxKind.income, order = 4),
        C("in.other", R.string.cat_other, "plus", 0x94A3B8, kind = TxKind.income, order = 5),
    )

    fun categories(ctx: Context): List<SpendCategory> = list.map {
        SpendCategory(it.id, ctx.getString(it.name), it.icon, it.color, it.parent, it.kind, it.order)
    }

    fun fresh(ctx: Context): AppData {
        val card = Account(name = ctx.getString(R.string.account_card), kind = AccountKind.card, currency = "EUR", colorHex = 0x60A5FA, isDefault = true)
        val cash = Account(name = ctx.getString(R.string.account_cash), kind = AccountKind.cash, currency = "EUR", colorHex = 0x34D399)
        return AppData(accounts = listOf(card, cash), categories = categories(ctx))
    }
}
