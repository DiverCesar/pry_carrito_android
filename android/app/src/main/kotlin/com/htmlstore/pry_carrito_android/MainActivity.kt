package com.htmlstore.pry_carrito_android

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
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
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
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
}
