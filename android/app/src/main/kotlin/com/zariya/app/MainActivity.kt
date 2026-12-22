package com.zariya.app

import android.os.Bundle
import android.view.WindowManager
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_WEAK
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.activity.result.contract.ActivityResultContracts
import android.content.Intent
import android.provider.ContactsContract
import com.zariya.app.camera.GuidedScanActivity
import com.zariya.app.sos.SosManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the Flutter UI and shows the fingerprint prompt for it (see biometric_gate.dart).
 * Also does the native side of the hidden SOS alert (see sos_service.dart).
 */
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

    private lateinit var sosChannel: MethodChannel

    /** The Flutter call waiting for the contact picker (and then the permission prompt). */
    private var pendingContactPick: MethodChannel.Result? = null
    private var pickedContactName: String? = null

    private val contactPicker = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { picked ->
        val result = pendingContactPick ?: return@registerForActivityResult
        val uri = picked.data?.data
        val contact = if (picked.resultCode == RESULT_OK && uri != null) SosManager.readPickedContact(this, uri) else null
        if (contact == null) {
            pendingContactPick = null
            result.success(null)
            return@registerForActivityResult
        }
        SosManager.setContact(this, contact)
        pickedContactName = contact.name
        sosPermissions.launch(SosManager.sosPermissions)
    }

    private val sosPermissions = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        val result = pendingContactPick ?: return@registerForActivityResult
        pendingContactPick = null
        result.success(mapOf("name" to pickedContactName, "canSend" to SosManager.canSendSms(this)))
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
                    scanLauncher.launch(
                        Intent(this, GuidedScanActivity::class.java)
                            .putExtra(GuidedScanActivity.EXTRA_INTRO, call.argument<String>("intro"))
                            .putExtra(GuidedScanActivity.EXTRA_NOT_PAYMENT_QR, call.argument<String>("notPaymentQr"))
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        sosChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.zariya.app/sos")
        sosChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "contactName" -> result.success(SosManager.getContact(this)?.name)
                "trigger" -> result.success(SosManager.trigger(this))
                "pickContact" -> pickSosContact(result)
                else -> result.notImplemented()
            }
        }
    }

    /** Replies with {name, canSend}, or null if no contact was chosen. */
    private fun pickSosContact(result: MethodChannel.Result) {
        if (pendingContactPick != null) {
            result.success(null)
            return
        }
        pendingContactPick = result
        try {
            contactPicker.launch(Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI))
        } catch (e: Exception) {
            pendingContactPick = null
            result.success(null)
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
