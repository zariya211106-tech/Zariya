package com.zariya.app

import android.os.Bundle
import android.view.WindowManager
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_WEAK
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.activity.result.contract.ActivityResultContracts
import com.zariya.app.camera.GuidedScanActivity
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Hosts the Flutter UI and shows the fingerprint prompt for it (see biometric_gate.dart). */
class MainActivity : FlutterFragmentActivity() {

    private lateinit var channel: MethodChannel
    private lateinit var scannerChannel: MethodChannel
    private val scanLauncher = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { activityResult ->
        val data = activityResult.data
        if (activityResult.resultCode == RESULT_OK && data != null) {
            scannerChannel.invokeMethod(
                "guidedScanResult",
                mapOf(
                    "qr" to data.getStringExtra(GuidedScanActivity.EXTRA_QR),
                    "merchantName" to data.getStringExtra(GuidedScanActivity.EXTRA_MERCHANT_NAME),
                ),
            )
        } else {
            scannerChannel.invokeMethod("guidedScanCancelled", null)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.zariya.app/platform")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "authenticate" -> authenticate(call, result)
                "closeApp" -> {
                    result.success(null)
                    finish()
                }
                else -> result.notImplemented()
            }
        }
        scannerChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.zariya.app/scanner")
        scannerChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "startGuidedScan" -> {
                    scanLauncher.launch(android.content.Intent(this, GuidedScanActivity::class.java))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Replies with the name of an AuthOutcome; calls "failedAttempt" for each finger not recognised. */
    private fun authenticate(call: MethodCall, result: MethodChannel.Result) {
        val status = BiometricManager.from(this).canAuthenticate(BIOMETRIC_WEAK)
        if (status != BiometricManager.BIOMETRIC_SUCCESS) {
            result.success("unavailable")
            return
        }
        if (supportFragmentManager.isStateSaved) { // the app has just gone to the background
            result.success("cancelled")
            return
        }
        val callback = object : BiometricPrompt.AuthenticationCallback() {
            private var replied = false

            private fun reply(outcome: String) {
                if (replied) return
                replied = true
                result.success(outcome)
            }

            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) = reply("succeeded")

            override fun onAuthenticationFailed() = channel.invokeMethod("failedAttempt", null)

            override fun onAuthenticationError(errorCode: Int, errString: CharSequence) =
                reply(if (errorCode in UNAVAILABLE_ERRORS) "unavailable" else "cancelled")
        }
        BiometricPrompt(this, ContextCompat.getMainExecutor(this), callback).authenticate(
            BiometricPrompt.PromptInfo.Builder()
                .setTitle(call.argument<String>("title")!!)
                .setSubtitle(call.argument<String>("subtitle")!!)
                .setNegativeButtonText(call.argument<String>("cancel")!!)
                .setAllowedAuthenticators(BIOMETRIC_WEAK)
                .build()
        )
    }

    private companion object {
        val UNAVAILABLE_ERRORS = setOf(
            BiometricPrompt.ERROR_HW_UNAVAILABLE,
            BiometricPrompt.ERROR_HW_NOT_PRESENT,
            BiometricPrompt.ERROR_NO_BIOMETRICS,
            BiometricPrompt.ERROR_SECURITY_UPDATE_REQUIRED,
        )
    }
}
