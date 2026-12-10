package com.htmlstore.pry_carrito_android

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {

    companion object {
        private const val HARDWARE_CHANNEL = "com.htmlstore.pry_carrito/hardware"
        private const val SENSORS_CHANNEL = "com.htmlstore.pry_carrito/sensors"
        private const val SQLITE_CHANNEL = "com.htmlstore.pry_carrito/sqlite"
        private const val REQUEST_KEYGUARD = 4102
    }

    private lateinit var dbHelper: HtmlStoreDbHelper
    private var pendingKeyguardResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        dbHelper = HtmlStoreDbHelper(applicationContext)

        setupHardwareChannel(flutterEngine)
        setupSensorsChannel(flutterEngine)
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
                    "shareFile" -> {
                        val path = call.argument<String>("path")
                        val mimeType = call.argument<String>("mimeType") ?: "application/pdf"
                        val subject = call.argument<String>("subject") ?: "Factura HTMLStore"
                        val text = call.argument<String>("text") ?: ""
                        if (path.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            result.success(shareLocalFile(path, mimeType, subject, text))
                        }
                    }
                    "openPdfFile" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            result.success(openLocalPdf(path))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun setupSensorsChannel(flutterEngine: FlutterEngine) {
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SENSORS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var sensorManager: SensorManager? = null
                private var listener: SensorEventListener? = null
                private var gx = 0.0
                private var gy = 0.0
                private var gz = 0.0
                private var ax = 0.0
                private var ay = 0.0
                private var az = 9.81

                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    if (events == null) return
                    val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
                    sensorManager = sm
                    val gyro = sm?.getDefaultSensor(Sensor.TYPE_GYROSCOPE)
                    val accel = sm?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
                    if (sm == null || (gyro == null && accel == null)) {
                        events.success(
                            mapOf(
                                "available" to false,
                                "gx" to 0.0,
                                "gy" to 0.0,
                                "gz" to 0.0,
                                "ax" to 0.0,
                                "ay" to 0.0,
                                "az" to 9.81,
                                "magnitude" to 9.81,
                            )
                        )
                        return
                    }

                    listener = object : SensorEventListener {
                        override fun onSensorChanged(event: SensorEvent?) {
                            if (event == null) return
                            when (event.sensor.type) {
                                Sensor.TYPE_GYROSCOPE -> {
                                    gx = event.values[0].toDouble()
                                    gy = event.values[1].toDouble()
                                    gz = event.values[2].toDouble()
                                }
                                Sensor.TYPE_ACCELEROMETER -> {
                                    ax = event.values[0].toDouble()
                                    ay = event.values[1].toDouble()
                                    az = event.values[2].toDouble()
                                }
                            }
                            val magnitude = sqrt(ax * ax + ay * ay + az * az)
                            events.success(
                                mapOf(
                                    "available" to true,
                                    "gx" to gx,
                                    "gy" to gy,
                                    "gz" to gz,
                                    "ax" to ax,
                                    "ay" to ay,
                                    "az" to az,
                                    "magnitude" to magnitude,
                                )
                            )
                        }

                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
                    }

                    gyro?.let { sm.registerListener(listener, it, SensorManager.SENSOR_DELAY_UI) }
                    accel?.let { sm.registerListener(listener, it, SensorManager.SENSOR_DELAY_UI) }
                }

                override fun onCancel(arguments: Any?) {
                    listener?.let { sensorManager?.unregisterListener(it) }
                    listener = null
                }
            })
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
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("SQLITE_ERROR", e.message, null)
                }
            }
    }

    private fun collectHardwareSpecs(): Map<String, Any> {
        val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        val hasGyro = sm?.getDefaultSensor(Sensor.TYPE_GYROSCOPE) != null
        val hasAccel = sm?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null
        val hasCamera = packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)
        val hasVibrator = getVibrator()?.hasVibrator() == true
        val canBiometric = canUseBiometrics()

        return mapOf(
            "hasGyroscope" to hasGyro,
            "hasAccelerometer" to hasAccel,
            "hasCamera" to hasCamera,
            "hasVibrator" to hasVibrator,
            "canAuthenticateBiometrics" to canBiometric,
            "sdkInt" to Build.VERSION.SDK_INT,
            "deviceModel" to "${Build.MANUFACTURER} ${Build.MODEL}",
        )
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

                    override fun onAuthenticationFailed() {
                        // Permite reintentar hasta que el usuario cancele o acierte
                    }
                }
            )
            return
        }

        // Fallback API 24-27 con KeyguardManager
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

    private fun shareLocalFile(
        path: String,
        mimeType: String,
        subject: String,
        text: String
    ): Boolean {
        return try {
            val file = File(path)
            if (!file.exists()) return false
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, subject)
                if (text.isNotBlank()) putExtra(Intent.EXTRA_TEXT, text)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, subject))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openLocalPdf(path: String): Boolean {
        return try {
            val file = File(path)
            if (!file.exists()) return false
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/pdf")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
