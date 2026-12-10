package com.htmlstore.pry_carrito_android

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.Locale

class MainActivity : FlutterActivity() {

    companion object {
        private const val HARDWARE_CHANNEL = "com.htmlstore.pry_carrito/hardware"
        private const val SQLITE_CHANNEL = "com.htmlstore.pry_carrito/sqlite"
        private const val REQUEST_KEYGUARD = 4102
        private const val REQUEST_LOCATION_PERMISSION = 4103
    }

    private lateinit var dbHelper: HtmlStoreDbHelper
    private var pendingKeyguardResult: MethodChannel.Result? = null
    private var pendingLocationResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        dbHelper = HtmlStoreDbHelper(applicationContext)

        setupHardwareChannel(flutterEngine)
        setupSqliteChannel(flutterEngine)
    }

    private fun setupHardwareChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HARDWARE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getHardwareSpecs" -> result.success(collectHardwareSpecs())
                    "vibrate" -> {
                        val pattern = call.argument<String>("type") ?: "light"
                        triggerVibration(pattern)
                        result.success(true)
                    }
                    "authenticateBiometric" -> {
                        val title = call.argument<String>("title") ?: "Verificación biométrica"
                        val subtitle = call.argument<String>("subtitle")
                            ?: "Confirma tu identidad para continuar"
                        authenticateUser(title, subtitle, result)
                    }
                    "getCurrentAddress" -> resolveCurrentAddress(result)
                    "shareText" -> {
                        val subject = call.argument<String>("subject") ?: "HTMLStore"
                        val text = call.argument<String>("text") ?: ""
                        result.success(sharePlainText(subject, text))
                    }
                    "shareFile" -> {
                        val path = call.argument<String>("path")
                        val mimeType = call.argument<String>("mimeType") ?: "application/pdf"
                        val subject = call.argument<String>("subject") ?: "Factura HTMLStore"
                        val text = call.argument<String>("text") ?: ""
                        if (path.isNullOrBlank()) {
                            result.success(mapOf("ok" to false, "error" to "Ruta de archivo vacía."))
                        } else {
                            result.success(shareLocalFile(path, mimeType, subject, text))
                        }
                    }
                    "openPdfFile" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.success(mapOf("ok" to false, "error" to "Ruta de PDF vacía."))
                        } else {
                            result.success(openLocalPdf(path))
                        }
                    }
                    "areNotificationsEnabled" -> {
                        result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
                    }
                    "openNotificationSettings" -> {
                        result.success(openAppNotificationSettings())
                    }
                    "generateBrandedInvoicePdf" -> {
                        @Suppress("UNCHECKED_CAST")
                        val args = call.arguments as? Map<String, Any?>
                        if (args == null) {
                            result.success(false)
                        } else {
                            result.success(generateBrandedInvoicePdf(args))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("UNCHECKED_CAST")
    private fun setupSqliteChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SQLITE_CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "getUsers" -> result.success(dbHelper.getUsers())
                        "findUserByEmail" -> {
                            val email = call.argument<String>("email") ?: ""
                            result.success(dbHelper.findUserByEmail(email))
                        }
                        "upsertUser" -> {
                            val data = call.arguments as Map<String, Any?>
                            dbHelper.upsertUser(data)
                            result.success(true)
                        }
                        "deleteUser" -> {
                            val userId = call.argument<String>("userId") ?: ""
                            dbHelper.deleteUser(userId)
                            result.success(true)
                        }
                        "getProducts" -> result.success(dbHelper.getProducts())
                        "upsertProduct" -> {
                            val data = call.arguments as Map<String, Any?>
                            dbHelper.upsertProduct(data)
                            result.success(true)
                        }
                        "deleteProduct" -> {
                            val id = (call.argument<Number>("id") ?: 0).toInt()
                            dbHelper.deleteProduct(id)
                            result.success(true)
                        }
                        "getFavorites" -> result.success(dbHelper.getFavorites())
                        "setFavorite" -> {
                            val id = (call.argument<Number>("productId") ?: 0).toInt()
                            val fav = call.argument<Boolean>("isFavorite") ?: false
                            dbHelper.setFavorite(id, fav)
                            result.success(true)
                        }
                        "getCart" -> result.success(dbHelper.getCart())
                        "setCartQuantity" -> {
                            val id = (call.argument<Number>("productId") ?: 0).toInt()
                            val qty = (call.argument<Number>("quantity") ?: 0).toInt()
                            dbHelper.setCartQuantity(id, qty)
                            result.success(true)
                        }
                        "clearCart" -> {
                            dbHelper.clearCart()
                            result.success(true)
                        }
                        "getOrders" -> result.success(dbHelper.getOrders())
                        "upsertOrder" -> {
                            val data = call.arguments as Map<String, Any?>
                            dbHelper.upsertOrder(data)
                            result.success(true)
                        }
                        "updateOrderStatus" -> {
                            val id = call.argument<String>("orderId") ?: ""
                            val status = call.argument<String>("status") ?: ""
                            val updatedAt = call.argument<String>("updatedAt") ?: ""
                            dbHelper.updateOrderStatus(id, status, updatedAt)
                            result.success(true)
                        }
                        "getNotifications" -> result.success(dbHelper.getNotifications())
                        "insertNotification" -> {
                            val data = call.arguments as Map<String, Any?>
                            dbHelper.insertNotification(data)
                            result.success(true)
                        }
                        "markNotificationRead" -> {
                            val id = call.argument<String>("id") ?: ""
                            dbHelper.markNotificationRead(id)
                            result.success(true)
                        }
                        "markAllNotificationsRead" -> {
                            dbHelper.markAllNotificationsRead()
                            result.success(true)
                        }
                        "deleteNotification" -> {
                            val id = call.argument<String>("id") ?: ""
                            dbHelper.deleteNotification(id)
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("SQLITE_ERROR", e.message, null)
                }
            }
    }

    private fun collectHardwareSpecs(): Map<String, Any> {
        val hasCamera = packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)
        val hasLocation = packageManager.hasSystemFeature(PackageManager.FEATURE_LOCATION_GPS) ||
            packageManager.hasSystemFeature(PackageManager.FEATURE_LOCATION_NETWORK)
        val hasVibrator = getVibrator()?.hasVibrator() == true
        val canBiometric = canUseBiometrics()

        return mapOf(
            "hasCamera" to hasCamera,
            "hasLocation" to hasLocation,
            "hasVibrator" to hasVibrator,
            "canAuthenticateBiometrics" to canBiometric,
            "sdkInt" to Build.VERSION.SDK_INT,
            "deviceModel" to "${Build.MANUFACTURER} ${Build.MODEL}",
        )
    }

    private fun resolveCurrentAddress(result: MethodChannel.Result) {
        val fineGranted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        val coarseGranted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_COARSE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED

        if (!fineGranted && !coarseGranted) {
            pendingLocationResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION
                ),
                REQUEST_LOCATION_PERMISSION
            )
            return
        }

        fetchLocationAndReverseGeocode(result)
    }

    @Suppress("MissingPermission")
    private fun fetchLocationAndReverseGeocode(result: MethodChannel.Result) {
        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (lm == null) {
            result.success(mapOf("ok" to false, "error" to "Servicio de ubicación no disponible."))
            return
        }

        val providers = listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER,
            LocationManager.PASSIVE_PROVIDER
        )
        var bestLocation: Location? = null
        for (provider in providers) {
            if (!lm.isProviderEnabled(provider)) continue
            val candidate = try {
                lm.getLastKnownLocation(provider)
            } catch (_: Exception) {
                null
            }
            if (candidate != null &&
                (bestLocation == null || candidate.accuracy < bestLocation.accuracy)
            ) {
                bestLocation = candidate
            }
        }

        if (bestLocation != null) {
            geocodeLocation(bestLocation, result)
            return
        }

        val activeProvider = when {
            lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER) -> LocationManager.NETWORK_PROVIDER
            lm.isProviderEnabled(LocationManager.GPS_PROVIDER) -> LocationManager.GPS_PROVIDER
            else -> null
        }

        if (activeProvider == null) {
            result.success(mapOf("ok" to false, "error" to "Activa el GPS para obtener tu dirección."))
            return
        }

        var completed = false
        val handler = Handler(Looper.getMainLooper())
        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (completed) return
                completed = true
                lm.removeUpdates(this)
                geocodeLocation(location, result)
            }

            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
        }

        try {
            lm.requestLocationUpdates(activeProvider, 0L, 0f, listener, Looper.getMainLooper())
            handler.postDelayed({
                if (!completed) {
                    completed = true
                    lm.removeUpdates(listener)
                    result.success(
                        mapOf("ok" to false, "error" to "No se pudo fijar la ubicación GPS a tiempo.")
                    )
                }
            }, 6000L)
        } catch (e: Exception) {
            result.success(mapOf("ok" to false, "error" to (e.message ?: "Error obteniendo ubicación.")))
        }
    }

    private fun geocodeLocation(location: Location, result: MethodChannel.Result) {
        Thread {
            val formatted = try {
                val geocoder = Geocoder(this, Locale("es", "EC"))
                @Suppress("DEPRECATION")
                val list = geocoder.getFromLocation(location.latitude, location.longitude, 1)
                val addr = list?.firstOrNull()
                if (addr != null) {
                    val parts = listOfNotNull(
                        addr.thoroughfare ?: addr.featureName,
                        addr.subLocality,
                        addr.locality ?: addr.subAdminArea
                    ).map { it.trim() }.filter { it.isNotEmpty() }.distinct()
                    if (parts.isNotEmpty()) {
                        parts.joinToString(", ")
                    } else {
                        "Lat ${"%.5f".format(location.latitude)}, Lon ${"%.5f".format(location.longitude)}"
                    }
                } else {
                    "Lat ${"%.5f".format(location.latitude)}, Lon ${"%.5f".format(location.longitude)}"
                }
            } catch (_: Exception) {
                "Lat ${"%.5f".format(location.latitude)}, Lon ${"%.5f".format(location.longitude)}"
            }
            runOnUiThread {
                result.success(
                    mapOf(
                        "ok" to true,
                        "address" to formatted,
                        "latitude" to location.latitude,
                        "longitude" to location.longitude,
                    )
                )
            }
        }.start()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_LOCATION_PERMISSION) {
            val res = pendingLocationResult
            pendingLocationResult = null
            if (res == null) return
            val granted = grantResults.any { it == PackageManager.PERMISSION_GRANTED }
            if (granted) {
                fetchLocationAndReverseGeocode(res)
            } else {
                res.success(
                    mapOf("ok" to false, "error" to "Permiso de ubicación denegado por el usuario.")
                )
            }
        }
    }

    private fun getVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            vm?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun triggerVibration(type: String) {
        val vibrator = getVibrator() ?: return
        if (!vibrator.hasVibrator()) return
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                when (type) {
                    "success" -> vibrator.vibrate(
                        VibrationEffect.createWaveform(longArrayOf(0, 35, 45, 70), -1)
                    )
                    "heavy" -> vibrator.vibrate(
                        VibrationEffect.createOneShot(90L, VibrationEffect.DEFAULT_AMPLITUDE)
                    )
                    "medium" -> vibrator.vibrate(
                        VibrationEffect.createOneShot(45L, VibrationEffect.DEFAULT_AMPLITUDE)
                    )
                    else -> vibrator.vibrate(
                        VibrationEffect.createOneShot(22L, VibrationEffect.DEFAULT_AMPLITUDE)
                    )
                }
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(35L)
            }
        } catch (_: SecurityException) {
        }
    }

    private fun canUseBiometrics(): Boolean {
        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val hasDeviceCred = km?.isDeviceSecure == true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bm = getSystemService(BiometricManager::class.java)
            val status = bm?.canAuthenticate(
                BiometricManager.Authenticators.BIOMETRIC_WEAK or
                    BiometricManager.Authenticators.DEVICE_CREDENTIAL
            )
            return status == BiometricManager.BIOMETRIC_SUCCESS || hasDeviceCred
        }
        return hasDeviceCred
    }

    private fun authenticateUser(
        title: String,
        subtitle: String,
        result: MethodChannel.Result
    ) {
        if (!canUseBiometrics()) {
            result.success(false)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val cancellationSignal = CancellationSignal()
            val builder = BiometricPrompt.Builder(this)
                .setTitle(title)
                .setSubtitle(subtitle)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                builder.setAllowedAuthenticators(
                    BiometricManager.Authenticators.BIOMETRIC_WEAK or
                        BiometricManager.Authenticators.DEVICE_CREDENTIAL
                )
            } else {
                builder.setNegativeButton("Cancelar", mainExecutor) { _, _ ->
                    result.success(false)
                }
            }

            builder.build().authenticate(
                cancellationSignal,
                mainExecutor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(
                        authResult: BiometricPrompt.AuthenticationResult?
                    ) {
                        result.success(true)
                    }

                    override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                        result.success(false)
                    }

                    override fun onAuthenticationFailed() {}
                }
            )
            return
        }

        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        @Suppress("DEPRECATION")
        val intent = km?.createConfirmDeviceCredentialIntent(title, subtitle)
        if (intent != null) {
            pendingKeyguardResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQUEST_KEYGUARD)
        } else {
            result.success(false)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_KEYGUARD) {
            pendingKeyguardResult?.success(resultCode == Activity.RESULT_OK)
            pendingKeyguardResult = null
        }
    }

    private fun openAppNotificationSettings(): Boolean {
        return try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                }
            } else {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.fromParts("package", packageName, null)
                }
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun sharePlainText(subject: String, text: String): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_SUBJECT, subject)
                putExtra(Intent.EXTRA_TEXT, text)
            }
            startActivity(Intent.createChooser(intent, subject))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun shareLocalFile(
        path: String,
        mimeType: String,
        subject: String,
        text: String
    ): Map<String, Any> {
        return try {
            val file = File(path)
            if (!file.exists() || file.length() <= 0L) {
                return mapOf("ok" to false, "error" to "El archivo PDF no existe o está vacío.")
            }
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, subject)
                if (text.isNotBlank()) putExtra(Intent.EXTRA_TEXT, text)
                clipData = ClipData.newRawUri(subject, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val chooser = Intent.createChooser(intent, subject).apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(chooser)
            mapOf("ok" to true)
        } catch (e: Exception) {
            mapOf(
                "ok" to false,
                "error" to (e.localizedMessage ?: "No se pudo compartir el archivo.")
            )
        }
    }

    private fun openLocalPdf(path: String): Map<String, Any> {
        return try {
            val file = File(path)
            if (!file.exists() || file.length() <= 0L) {
                return mapOf("ok" to false, "error" to "El comprobante PDF no existe o está vacío.")
            }
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/pdf")
                clipData = ClipData.newRawUri("Comprobante HTMLStore", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val chooser = Intent.createChooser(intent, "Abrir comprobante PDF").apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(chooser)
            mapOf("ok" to true)
        } catch (e: Exception) {
            mapOf(
                "ok" to false,
                "error" to (e.localizedMessage ?: "No se pudo abrir el comprobante PDF.")
            )
        }
    }

    @Suppress("UNCHECKED_CAST")
    private fun generateBrandedInvoicePdf(args: Map<String, Any?>): Boolean {
        val outputPath = args["outputPath"] as? String ?: return false
        val orderId = args["orderId"] as? String ?: "ORD-000"
        val createdAtLabel = args["createdAtLabel"] as? String ?: ""
        val status = args["status"] as? String ?: "Registrado"
        val deliveryMode = args["deliveryMode"] as? String ?: "Retiro en tienda"
        val customerName = args["customerName"] as? String ?: "Cliente"
        val customerEmail = args["customerEmail"] as? String ?: ""
        val customerPhone = args["customerPhone"] as? String ?: "N/A"
        val customerAddress = args["customerAddress"] as? String ?: "Retiro en tienda"
        val subtotal = (args["subtotal"] as? Number)?.toDouble() ?: 0.0
        val iva = (args["iva"] as? Number)?.toDouble() ?: 0.0
        val total = (args["total"] as? Number)?.toDouble() ?: 0.0
        val rawItems = args["items"] as? List<Map<String, Any?>> ?: emptyList()

        val document = PdfDocument()
        return try {
            val pageWidth = 595
            val pageHeight = 842
            val margin = 36f
            val contentWidth = pageWidth - (margin * 2)

            val wineColor = Color.parseColor("#8E1C3A")
            val wineSoft = Color.parseColor("#F5E8EC")
            val surfaceBg = Color.parseColor("#F7F7F8")
            val altRowBg = Color.parseColor("#FAFAFC")
            val borderColor = Color.parseColor("#E6E6EA")
            val textDark = Color.parseColor("#111114")
            val textMuted = Color.parseColor("#5C5C66")
            val white = Color.WHITE

            val pageInfo = PdfDocument.PageInfo.Builder(pageWidth, pageHeight, 1).create()
            val page = document.startPage(pageInfo)
            val canvas: Canvas = page.canvas

            val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG)
            val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 1f
                color = borderColor
            }
            val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = white
                textSize = 20f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            val subtitlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#F3D6DF")
                textSize = 9.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                letterSpacing = 0.08f
            }
            val labelPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = textMuted
                textSize = 9.5f
            }
            val valuePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = textDark
                textSize = 10.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            val bodyPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = textDark
                textSize = 10f
            }

            // 1. Header Banner HTMLStore Wine
            val headerTop = margin
            val headerHeight = 96f
            val headerRect = RectF(margin, headerTop, pageWidth - margin, headerTop + headerHeight)
            fillPaint.color = wineColor
            canvas.drawRoundRect(headerRect, 14f, 14f, fillPaint)

            // Logo asset sobre pastilla blanca
            val logoBadgeRect = RectF(margin + 16f, headerTop + 18f, margin + 76f, headerTop + 78f)
            fillPaint.color = white
            canvas.drawRoundRect(logoBadgeRect, 12f, 12f, fillPaint)

            val assetKey = FlutterInjector.instance().flutterLoader()
                .getLookupKeyForAsset("lib/assets/img/logo.png")
            val logoBitmap = try {
                assets.open(assetKey).use { BitmapFactory.decodeStream(it) }
            } catch (_: Exception) {
                null
            }
            if (logoBitmap != null) {
                val scaled = Bitmap.createScaledBitmap(logoBitmap, 44, 44, true)
                canvas.drawBitmap(scaled, margin + 24f, headerTop + 26f, null)
            }

            canvas.drawText("HTMLStore", margin + 92f, headerTop + 42f, titlePaint)
            canvas.drawText("COMPROBANTE ELECTRÓNICO", margin + 92f, headerTop + 60f, subtitlePaint)
            val subLocPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#F8EBEF")
                textSize = 9.5f
            }
            canvas.drawText("Ecuador · Tienda Gamer & Tecnología", margin + 92f, headerTop + 75f, subLocPaint)

            // Bloque derecho del header: número de orden y fecha
            val rightHeaderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = white
                textSize = 12f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.RIGHT
            }
            val rightDatePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#F3D6DF")
                textSize = 9.5f
                textAlign = Paint.Align.RIGHT
            }
            canvas.drawText(orderId, pageWidth - margin - 18f, headerTop + 38f, rightHeaderPaint)
            canvas.drawText("Emitido: $createdAtLabel", pageWidth - margin - 18f, headerTop + 55f, rightDatePaint)

            // Pill de estado
            val pillTextPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = wineColor
                textSize = 9.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.RIGHT
            }
            val statusWidth = pillTextPaint.measureText(status) + 20f
            val pillRect = RectF(
                pageWidth - margin - 18f - statusWidth,
                headerTop + 63f,
                pageWidth - margin - 18f,
                headerTop + 82f
            )
            fillPaint.color = white
            canvas.drawRoundRect(pillRect, 10f, 10f, fillPaint)
            canvas.drawText(status, pageWidth - margin - 28f, headerTop + 76f, pillTextPaint)

            // 2. Tarjetas segmentadas: Cliente + Pedido
            val cardsTop = headerTop + headerHeight + 18f
            val gap = 12f
            val cardW = (contentWidth - gap) / 2f

            val addressLayout = StaticLayout.Builder.obtain(
                customerAddress,
                0,
                customerAddress.length,
                bodyPaint,
                (cardW - 28f).toInt()
            ).setAlignment(Layout.Alignment.ALIGN_NORMAL).setLineSpacing(2f, 1f).build()

            val cardH = maxOf(108f, 82f + addressLayout.height)
            val leftCard = RectF(margin, cardsTop, margin + cardW, cardsTop + cardH)
            val rightCard = RectF(margin + cardW + gap, cardsTop, pageWidth - margin, cardsTop + cardH)

            fillPaint.color = surfaceBg
            canvas.drawRoundRect(leftCard, 10f, 10f, fillPaint)
            canvas.drawRoundRect(leftCard, 10f, 10f, strokePaint)
            canvas.drawRoundRect(rightCard, 10f, 10f, fillPaint)
            canvas.drawRoundRect(rightCard, 10f, 10f, strokePaint)

            val sectionPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = wineColor
                textSize = 9.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            canvas.drawText("DATOS DEL CLIENTE", leftCard.left + 14f, cardsTop + 20f, sectionPaint)
            canvas.drawText(customerName, leftCard.left + 14f, cardsTop + 38f, valuePaint)
            canvas.drawText(customerEmail, leftCard.left + 14f, cardsTop + 53f, labelPaint)
            canvas.drawText("Tel: $customerPhone", leftCard.left + 14f, cardsTop + 67f, labelPaint)
            canvas.save()
            canvas.translate(leftCard.left + 14f, cardsTop + 73f)
            addressLayout.draw(canvas)
            canvas.restore()

            canvas.drawText("DETALLES DE ENTREGA", rightCard.left + 14f, cardsTop + 20f, sectionPaint)
            canvas.drawText("Modalidad: $deliveryMode", rightCard.left + 14f, cardsTop + 39f, valuePaint)
            canvas.drawText("Estado actual: $status", rightCard.left + 14f, cardsTop + 56f, bodyPaint)
            canvas.drawText("Moneda: USD (\$)", rightCard.left + 14f, cardsTop + 72f, labelPaint)
            canvas.drawText("Impuesto aplicado: IVA 15%", rightCard.left + 14f, cardsTop + 88f, labelPaint)

            // 3. Tabla de productos
            var y = cardsTop + cardH + 22f
            val tableHeaderRect = RectF(margin, y, pageWidth - margin, y + 28f)
            fillPaint.color = wineSoft
            canvas.drawRoundRect(tableHeaderRect, 8f, 8f, fillPaint)

            val thLeft = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = wineColor
                textSize = 9.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            val thRight = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = wineColor
                textSize = 9.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.RIGHT
            }
            canvas.drawText("CANT.", margin + 12f, y + 18f, thLeft)
            canvas.drawText("PRODUCTO", margin + 58f, y + 18f, thLeft)
            canvas.drawText("P. UNIT", pageWidth - margin - 92f, y + 18f, thRight)
            canvas.drawText("SUBTOTAL", pageWidth - margin - 12f, y + 18f, thRight)
            y += 32f

            val numRightPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = textDark
                textSize = 10f
                textAlign = Paint.Align.RIGHT
            }
            val rowDivider = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = borderColor
                strokeWidth = 0.8f
            }

            for ((idx, item) in rawItems.withIndex()) {
                if (y > pageHeight - 190f) break
                val qty = (item["quantity"] as? Number)?.toInt() ?: 1
                val name = item["productName"] as? String ?: "Producto"
                val unitPrice = (item["unitPrice"] as? Number)?.toDouble() ?: 0.0
                val lineTotal = unitPrice * qty

                val nameLayout = StaticLayout.Builder.obtain(
                    name,
                    0,
                    name.length,
                    bodyPaint,
                    290
                ).setAlignment(Layout.Alignment.ALIGN_NORMAL).setMaxLines(2).build()

                val rowH = maxOf(28f, nameLayout.height + 12f)
                if (idx % 2 == 1) {
                    fillPaint.color = altRowBg
                    canvas.drawRect(margin, y, pageWidth - margin, y + rowH, fillPaint)
                }
                canvas.drawText("${qty}x", margin + 14f, y + 18f, bodyPaint)
                canvas.save()
                canvas.translate(margin + 58f, y + 7f)
                nameLayout.draw(canvas)
                canvas.restore()
                canvas.drawText(
                    String.format(Locale.US, "\$%.2f", unitPrice),
                    pageWidth - margin - 92f,
                    y + 18f,
                    numRightPaint
                )
                canvas.drawText(
                    String.format(Locale.US, "\$%.2f", lineTotal),
                    pageWidth - margin - 12f,
                    y + 18f,
                    numRightPaint
                )
                y += rowH
                canvas.drawLine(margin, y, pageWidth - margin, y, rowDivider)
            }

            // 4. Tarjeta de Totales
            val summaryTop = maxOf(y + 18f, pageHeight - 195f).coerceAtMost(pageHeight - 160f)
            val summaryW = 240f
            val summaryLeft = pageWidth - margin - summaryW
            val summaryRect = RectF(summaryLeft, summaryTop, pageWidth - margin, summaryTop + 96f)
            fillPaint.color = surfaceBg
            canvas.drawRoundRect(summaryRect, 10f, 10f, fillPaint)
            val wineStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 1.2f
                color = wineColor
            }
            canvas.drawRoundRect(summaryRect, 10f, 10f, wineStroke)

            val sumLabelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = textMuted
                textSize = 10.5f
            }
            val sumValPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = textDark
                textSize = 10.5f
                textAlign = Paint.Align.RIGHT
            }
            val totalLabelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = wineColor
                textSize = 12.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            val totalValPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = wineColor
                textSize = 13.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.RIGHT
            }

            canvas.drawText("Subtotal", summaryLeft + 16f, summaryTop + 26f, sumLabelPaint)
            canvas.drawText(
                String.format(Locale.US, "\$%.2f", subtotal),
                summaryRect.right - 16f,
                summaryTop + 26f,
                sumValPaint
            )
            canvas.drawText("IVA (15%)", summaryLeft + 16f, summaryTop + 46f, sumLabelPaint)
            canvas.drawText(
                String.format(Locale.US, "\$%.2f", iva),
                summaryRect.right - 16f,
                summaryTop + 46f,
                sumValPaint
            )
            canvas.drawLine(
                summaryLeft + 16f,
                summaryTop + 58f,
                summaryRect.right - 16f,
                summaryTop + 58f,
                rowDivider
            )
            canvas.drawText("TOTAL PAGADO", summaryLeft + 16f, summaryTop + 80f, totalLabelPaint)
            canvas.drawText(
                String.format(Locale.US, "\$%.2f", total),
                summaryRect.right - 16f,
                summaryTop + 80f,
                totalValPaint
            )

            // 5. Pie de página
            val footerY = pageHeight - 36f
            canvas.drawLine(margin, footerY - 14f, pageWidth - margin, footerY - 14f, rowDivider)
            val footerPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = textMuted
                textSize = 9f
                textAlign = Paint.Align.CENTER
            }
            canvas.drawText(
                "Gracias por tu compra en HTMLStore · Comprobante electrónico v1.2.4",
                pageWidth / 2f,
                footerY,
                footerPaint
            )

            document.finishPage(page)

            val outFile = File(outputPath)
            outFile.parentFile?.mkdirs()
            FileOutputStream(outFile).use { stream ->
                document.writeTo(stream)
                stream.flush()
            }
            outFile.exists() && outFile.length() > 0L
        } catch (_: Exception) {
            false
        } finally {
            document.close()
        }
    }
}
