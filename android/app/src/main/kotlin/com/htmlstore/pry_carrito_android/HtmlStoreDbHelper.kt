package com.htmlstore.pry_carrito_android

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper

class HtmlStoreDbHelper(context: Context) : SQLiteOpenHelper(context, DB_NAME, null, DB_VERSION) {

    companion object {
        private const val DB_NAME = "htmlstore_local.db"
        private const val DB_VERSION = 1
    }

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE users (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                email TEXT UNIQUE NOT NULL,
                phone TEXT NOT NULL,
                address TEXT NOT NULL,
                role TEXT NOT NULL,
                password_hash TEXT NOT NULL,
                salt TEXT NOT NULL,
                avatar_path TEXT,
                biometric_enabled INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL
            )
            """.trimIndent()
        )
        db.execSQL(
            """
            CREATE TABLE products (
                id INTEGER PRIMARY KEY,
                sku TEXT NOT NULL,
                name TEXT NOT NULL,
                price REAL NOT NULL,
                category TEXT NOT NULL,
                stock INTEGER NOT NULL,
                description TEXT NOT NULL,
                gallery_json TEXT NOT NULL,
                featured INTEGER NOT NULL DEFAULT 0
            )
            """.trimIndent()
        )
        db.execSQL(
            """
            CREATE TABLE favorites (
                product_id INTEGER PRIMARY KEY
            )
            """.trimIndent()
        )
        db.execSQL(
            """
            CREATE TABLE cart_items (
                product_id INTEGER PRIMARY KEY,
                quantity INTEGER NOT NULL
            )
            """.trimIndent()
        )
        db.execSQL(
            """
            CREATE TABLE orders (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                user_name TEXT NOT NULL,
                items_json TEXT NOT NULL,
                subtotal REAL NOT NULL,
                iva REAL NOT NULL,
                total REAL NOT NULL,
                status TEXT NOT NULL,
                delivery_mode TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
            )
            """.trimIndent()
        )
        db.execSQL(
            """
            CREATE TABLE notifications (
                id TEXT PRIMARY KEY,
                user_id TEXT NOT NULL,
                title TEXT NOT NULL,
                body TEXT NOT NULL,
                order_id TEXT NOT NULL,
                order_status TEXT NOT NULL,
                source TEXT NOT NULL,
                is_read INTEGER NOT NULL DEFAULT 0,
                received_at TEXT NOT NULL
            )
            """.trimIndent()
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        db.execSQL("DROP TABLE IF EXISTS notifications")
        db.execSQL("DROP TABLE IF EXISTS orders")
        db.execSQL("DROP TABLE IF EXISTS cart_items")
        db.execSQL("DROP TABLE IF EXISTS favorites")
        db.execSQL("DROP TABLE IF EXISTS products")
        db.execSQL("DROP TABLE IF EXISTS users")
        onCreate(db)
    }

    fun getUsers(): List<Map<String, Any?>> {
        val list = mutableListOf<Map<String, Any?>>()
        readableDatabase.rawQuery("SELECT * FROM users ORDER BY created_at DESC", null).use { c ->
            while (c.moveToNext()) {
                list.add(
                    mapOf(
                        "id" to c.getString(c.getColumnIndexOrThrow("id")),
                        "name" to c.getString(c.getColumnIndexOrThrow("name")),
                        "email" to c.getString(c.getColumnIndexOrThrow("email")),
                        "phone" to c.getString(c.getColumnIndexOrThrow("phone")),
                        "address" to c.getString(c.getColumnIndexOrThrow("address")),
                        "role" to c.getString(c.getColumnIndexOrThrow("role")),
                        "passwordHash" to c.getString(c.getColumnIndexOrThrow("password_hash")),
                        "salt" to c.getString(c.getColumnIndexOrThrow("salt")),
                        "avatarPath" to c.getString(c.getColumnIndexOrThrow("avatar_path")),
                        "biometricEnabled" to (c.getInt(c.getColumnIndexOrThrow("biometric_enabled")) == 1),
                        "createdAt" to c.getString(c.getColumnIndexOrThrow("created_at")),
                    )
                )
            }
        }
        return list
    }

    fun findUserByEmail(email: String): Map<String, Any?>? {
        readableDatabase.rawQuery(
            "SELECT * FROM users WHERE LOWER(email) = LOWER(?) LIMIT 1",
            arrayOf(email.trim())
        ).use { c ->
            if (c.moveToFirst()) {
                return mapOf(
                    "id" to c.getString(c.getColumnIndexOrThrow("id")),
                    "name" to c.getString(c.getColumnIndexOrThrow("name")),
                    "email" to c.getString(c.getColumnIndexOrThrow("email")),
                    "phone" to c.getString(c.getColumnIndexOrThrow("phone")),
                    "address" to c.getString(c.getColumnIndexOrThrow("address")),
                    "role" to c.getString(c.getColumnIndexOrThrow("role")),
                    "passwordHash" to c.getString(c.getColumnIndexOrThrow("password_hash")),
                    "salt" to c.getString(c.getColumnIndexOrThrow("salt")),
                    "avatarPath" to c.getString(c.getColumnIndexOrThrow("avatar_path")),
                    "biometricEnabled" to (c.getInt(c.getColumnIndexOrThrow("biometric_enabled")) == 1),
                    "createdAt" to c.getString(c.getColumnIndexOrThrow("created_at")),
                )
            }
        }
        return null
    }

    fun upsertUser(data: Map<String, Any?>) {
        val cv = ContentValues().apply {
            put("id", data["id"] as String)
            put("name", data["name"] as String)
            put("email", (data["email"] as String).trim().lowercase())
            put("phone", data["phone"] as String)
            put("address", data["address"] as String)
            put("role", data["role"] as String)
            put("password_hash", data["passwordHash"] as String)
            put("salt", data["salt"] as String)
            put("avatar_path", data["avatarPath"] as String?)
            put("biometric_enabled", if (data["biometricEnabled"] == true) 1 else 0)
            put("created_at", data["createdAt"] as String)
        }
        writableDatabase.insertWithOnConflict("users", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
    }

    fun deleteUser(userId: String) {
        writableDatabase.delete("users", "id = ?", arrayOf(userId))
        writableDatabase.delete("orders", "user_id = ?", arrayOf(userId))
        writableDatabase.delete("notifications", "user_id = ?", arrayOf(userId))
    }

    fun getProducts(): List<Map<String, Any?>> {
        val list = mutableListOf<Map<String, Any?>>()
        readableDatabase.rawQuery("SELECT * FROM products ORDER BY id ASC", null).use { c ->
            while (c.moveToNext()) {
                list.add(
                    mapOf(
                        "id" to c.getInt(c.getColumnIndexOrThrow("id")),
                        "sku" to c.getString(c.getColumnIndexOrThrow("sku")),
                        "name" to c.getString(c.getColumnIndexOrThrow("name")),
                        "price" to c.getDouble(c.getColumnIndexOrThrow("price")),
                        "category" to c.getString(c.getColumnIndexOrThrow("category")),
                        "stock" to c.getInt(c.getColumnIndexOrThrow("stock")),
                        "description" to c.getString(c.getColumnIndexOrThrow("description")),
                        "galleryJson" to c.getString(c.getColumnIndexOrThrow("gallery_json")),
                        "featured" to (c.getInt(c.getColumnIndexOrThrow("featured")) == 1),
                    )
                )
            }
        }
        return list
    }

    fun upsertProduct(data: Map<String, Any?>) {
        val cv = ContentValues().apply {
            put("id", (data["id"] as Number).toInt())
            put("sku", data["sku"] as String)
            put("name", data["name"] as String)
            put("price", (data["price"] as Number).toDouble())
            put("category", data["category"] as String)
            put("stock", (data["stock"] as Number).toInt())
            put("description", data["description"] as String)
            put("gallery_json", data["galleryJson"] as String)
            put("featured", if (data["featured"] == true) 1 else 0)
        }
        writableDatabase.insertWithOnConflict("products", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
    }

    fun deleteProduct(productId: Int) {
        writableDatabase.delete("products", "id = ?", arrayOf(productId.toString()))
        writableDatabase.delete("favorites", "product_id = ?", arrayOf(productId.toString()))
        writableDatabase.delete("cart_items", "product_id = ?", arrayOf(productId.toString()))
    }

    fun getFavorites(): List<Int> {
        val list = mutableListOf<Int>()
        readableDatabase.rawQuery("SELECT product_id FROM favorites", null).use { c ->
            while (c.moveToNext()) {
                list.add(c.getInt(0))
            }
        }
        return list
    }

    fun setFavorite(productId: Int, isFavorite: Boolean) {
        if (isFavorite) {
            val cv = ContentValues().apply { put("product_id", productId) }
            writableDatabase.insertWithOnConflict("favorites", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
        } else {
            writableDatabase.delete("favorites", "product_id = ?", arrayOf(productId.toString()))
        }
    }

    fun getCart(): Map<Int, Int> {
        val map = mutableMapOf<Int, Int>()
        readableDatabase.rawQuery("SELECT product_id, quantity FROM cart_items", null).use { c ->
            while (c.moveToNext()) {
                map[c.getInt(0)] = c.getInt(1)
            }
        }
        return map
    }

    fun setCartQuantity(productId: Int, quantity: Int) {
        if (quantity <= 0) {
            writableDatabase.delete("cart_items", "product_id = ?", arrayOf(productId.toString()))
        } else {
            val cv = ContentValues().apply {
                put("product_id", productId)
                put("quantity", quantity)
            }
            writableDatabase.insertWithOnConflict("cart_items", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
        }
    }

    fun clearCart() {
        writableDatabase.delete("cart_items", null, null)
    }

    fun getOrders(): List<Map<String, Any?>> {
        val list = mutableListOf<Map<String, Any?>>()
        readableDatabase.rawQuery("SELECT * FROM orders ORDER BY created_at DESC", null).use { c ->
            while (c.moveToNext()) {
                list.add(
                    mapOf(
                        "id" to c.getString(c.getColumnIndexOrThrow("id")),
                        "userId" to c.getString(c.getColumnIndexOrThrow("user_id")),
                        "userName" to c.getString(c.getColumnIndexOrThrow("user_name")),
                        "itemsJson" to c.getString(c.getColumnIndexOrThrow("items_json")),
                        "subtotal" to c.getDouble(c.getColumnIndexOrThrow("subtotal")),
                        "iva" to c.getDouble(c.getColumnIndexOrThrow("iva")),
                        "total" to c.getDouble(c.getColumnIndexOrThrow("total")),
                        "status" to c.getString(c.getColumnIndexOrThrow("status")),
                        "deliveryMode" to c.getString(c.getColumnIndexOrThrow("delivery_mode")),
                        "createdAt" to c.getString(c.getColumnIndexOrThrow("created_at")),
                        "updatedAt" to c.getString(c.getColumnIndexOrThrow("updated_at")),
                    )
                )
            }
        }
        return list
    }

    fun upsertOrder(data: Map<String, Any?>) {
        val cv = ContentValues().apply {
            put("id", data["id"] as String)
            put("user_id", data["userId"] as String)
            put("user_name", data["userName"] as String)
            put("items_json", data["itemsJson"] as String)
            put("subtotal", (data["subtotal"] as Number).toDouble())
            put("iva", (data["iva"] as Number).toDouble())
            put("total", (data["total"] as Number).toDouble())
            put("status", data["status"] as String)
            put("delivery_mode", data["deliveryMode"] as String)
            put("created_at", data["createdAt"] as String)
            put("updated_at", data["updatedAt"] as String)
        }
        writableDatabase.insertWithOnConflict("orders", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
    }

    fun updateOrderStatus(orderId: String, status: String, updatedAt: String) {
        val cv = ContentValues().apply {
            put("status", status)
            put("updated_at", updatedAt)
        }
        writableDatabase.update("orders", cv, "id = ?", arrayOf(orderId))
    }

    fun getNotifications(): List<Map<String, Any?>> {
        val list = mutableListOf<Map<String, Any?>>()
        readableDatabase.rawQuery("SELECT * FROM notifications ORDER BY received_at DESC", null).use { c ->
            while (c.moveToNext()) {
                list.add(
                    mapOf(
                        "id" to c.getString(c.getColumnIndexOrThrow("id")),
                        "userId" to c.getString(c.getColumnIndexOrThrow("user_id")),
                        "title" to c.getString(c.getColumnIndexOrThrow("title")),
                        "body" to c.getString(c.getColumnIndexOrThrow("body")),
                        "orderId" to c.getString(c.getColumnIndexOrThrow("order_id")),
                        "orderStatus" to c.getString(c.getColumnIndexOrThrow("order_status")),
                        "source" to c.getString(c.getColumnIndexOrThrow("source")),
                        "isRead" to (c.getInt(c.getColumnIndexOrThrow("is_read")) == 1),
                        "receivedAt" to c.getString(c.getColumnIndexOrThrow("received_at")),
                    )
                )
            }
        }
        return list
    }

    fun insertNotification(data: Map<String, Any?>) {
        val cv = ContentValues().apply {
            put("id", data["id"] as String)
            put("user_id", data["userId"] as String)
            put("title", data["title"] as String)
            put("body", data["body"] as String)
            put("order_id", data["orderId"] as String)
            put("order_status", data["orderStatus"] as String)
            put("source", data["source"] as String)
            put("is_read", if (data["isRead"] == true) 1 else 0)
            put("received_at", data["receivedAt"] as String)
        }
        writableDatabase.insertWithOnConflict("notifications", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
    }

    fun markNotificationRead(id: String) {
        val cv = ContentValues().apply { put("is_read", 1) }
        writableDatabase.update("notifications", cv, "id = ?", arrayOf(id))
    }

    fun markAllNotificationsRead() {
        val cv = ContentValues().apply { put("is_read", 1) }
        writableDatabase.update("notifications", cv, null, null)
    }

    fun deleteNotification(id: String) {
        writableDatabase.delete("notifications", "id = ?", arrayOf(id))
    }
}
