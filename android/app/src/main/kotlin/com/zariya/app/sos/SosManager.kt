package com.zariya.app.sos

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.ContactsContract
import android.telephony.SmsManager
import android.telephony.SubscriptionManager
import android.util.Log
import androidx.core.content.ContextCompat
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import com.google.android.gms.tasks.CancellationTokenSource

/**
 * The hidden emergency alert: a text message with the phone's location, sent to one trusted
 * contact. Ported from the NGO app's SosManager, with two changes so nobody nearby can tell:
 * nothing is spoken, and the SMS app is never opened (if the SMS can't be sent, it isn't).
 */
object SosManager {

    private const val TAG = "ZariyaSos"
    private const val PREFS_NAME = "zariya_sos_prefs"
    private const val KEY_CONTACT_NAME = "sos_contact_name"
    private const val KEY_CONTACT_PHONE = "sos_contact_phone"

    /** Ignore repeats this soon after an alert, so one emergency sends one message. */
    private const val COOLDOWN_MS = 30_000L

    /** How long to wait for a fresh location before using the last known one. */
    private const val LOCATION_TIMEOUT_MS = 8_000L

    private var lastAlertAt = 0L

    data class SosContact(val name: String, val phoneNumber: String)

    val sosPermissions = arrayOf(
        Manifest.permission.SEND_SMS,
        Manifest.permission.ACCESS_FINE_LOCATION,
        Manifest.permission.ACCESS_COARSE_LOCATION,
    )

    fun getContact(context: Context): SosContact? {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val phone = prefs.getString(KEY_CONTACT_PHONE, null)
        if (phone.isNullOrBlank()) return null
        return SosContact(prefs.getString(KEY_CONTACT_NAME, null) ?: phone, phone)
    }

    fun setContact(context: Context, contact: SosContact) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
            .putString(KEY_CONTACT_NAME, contact.name.trim())
            .putString(KEY_CONTACT_PHONE, contact.phoneNumber.trim())
            .apply()
    }

    /** Reads the contact the phone's contact picker returned (no contacts permission needed). */
    fun readPickedContact(context: Context, uri: Uri): SosContact? = try {
        context.contentResolver.query(
            uri,
            arrayOf(
                ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                ContactsContract.CommonDataKinds.Phone.NUMBER,
            ),
            null, null, null,
        )?.use { cursor ->
            if (!cursor.moveToFirst()) return@use null
            val number = cursor.getString(1)?.trim().orEmpty()
            if (number.isEmpty()) return@use null
            val name = cursor.getString(0)?.trim().takeUnless { it.isNullOrEmpty() } ?: number
            SosContact(name, number)
        }
    } catch (e: Exception) {
        Log.w(TAG, "Could not read the chosen contact", e)
        null
    }

    fun canSendSms(context: Context) = granted(context, Manifest.permission.SEND_SMS)

    /**
     * Starts the alert in the background and returns at once. True if it is on its way: a
     * contact is set and SMS is allowed (a repeat within [COOLDOWN_MS] also counts as sent).
     */
    fun trigger(context: Context): Boolean {
        val app = context.applicationContext
        val contact = getContact(app)
        if (contact == null || !canSendSms(app)) {
            Log.w(TAG, "SOS gesture ignored: no contact or no SMS permission")
            return false
        }
        val now = SystemClock.elapsedRealtime()
        if (lastAlertAt != 0L && now - lastAlertAt < COOLDOWN_MS) return true
        lastAlertAt = now
        fetchLocation(app) { location -> sendSms(app, contact.phoneNumber, location) }
        return true
    }

    /** One short, ordinary buzz: the same as any accepted gesture. */
    fun buzz(context: Context) {
        try {
            val vibrator = context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createOneShot(35, VibrationEffect.DEFAULT_AMPLITUDE))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(35)
            }
        } catch (_: Exception) {
        }
    }

    private fun granted(context: Context, permission: String) =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    @SuppressLint("MissingPermission")
    private fun fetchLocation(context: Context, onReady: (Location?) -> Unit) {
        if (!granted(context, Manifest.permission.ACCESS_FINE_LOCATION) &&
            !granted(context, Manifest.permission.ACCESS_COARSE_LOCATION)
        ) {
            onReady(null)
            return
        }
        val handler = Handler(Looper.getMainLooper())
        var delivered = false
        fun deliver(location: Location?) {
            if (delivered) return
            delivered = true
            onReady(location)
        }
        val timeout = Runnable { deliver(lastKnownLocation(context)) }
        handler.postDelayed(timeout, LOCATION_TIMEOUT_MS)
        try {
            val client = LocationServices.getFusedLocationProviderClient(context)
            client.getCurrentLocation(Priority.PRIORITY_HIGH_ACCURACY, CancellationTokenSource().token)
                .addOnSuccessListener { location ->
                    if (location != null) {
                        handler.removeCallbacks(timeout)
                        deliver(location)
                    } else {
                        client.lastLocation
                            .addOnSuccessListener { last ->
                                handler.removeCallbacks(timeout)
                                deliver(last ?: lastKnownLocation(context))
                            }
                    }
                }
                .addOnFailureListener {
                    handler.removeCallbacks(timeout)
                    deliver(lastKnownLocation(context))
                }
        } catch (e: Exception) {
            Log.w(TAG, "Location unavailable", e)
            handler.removeCallbacks(timeout)
            deliver(lastKnownLocation(context))
        }
    }

    @SuppressLint("MissingPermission")
    private fun lastKnownLocation(context: Context): Location? = try {
        val manager = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        manager?.getProviders(true)
            ?.mapNotNull { manager.getLastKnownLocation(it) }
            ?.minByOrNull { it.accuracy }
    } catch (_: Exception) {
        null
    }

    private fun sendSms(context: Context, phoneNumber: String, location: Location?) {
        val where = if (location != null) {
            "My location: https://maps.google.com/?q=${location.latitude},${location.longitude}"
        } else {
            "My location is not available."
        }
        val message = "EMERGENCY from Zariya. I need help. $where Please call me or come quickly."
        try {
            val sms = smsManager(context)
            sms.sendMultipartTextMessage(phoneNumber, null, sms.divideMessage(message), null, null)
            Log.i(TAG, "SOS sent (location ${if (location != null) "included" else "unavailable"})")
        } catch (e: Exception) {
            Log.e(TAG, "SOS could not be sent", e)
        }
    }

    /** The SIM chosen for SMS, so a dual-SIM phone never asks which one to use. */
    private fun smsManager(context: Context): SmsManager {
        val subscription = SubscriptionManager.getDefaultSmsSubscriptionId()
        val valid = subscription != SubscriptionManager.INVALID_SUBSCRIPTION_ID
        return when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
                val manager = context.getSystemService(SmsManager::class.java)
                if (valid) manager.createForSubscriptionId(subscription) else manager
            }
            valid -> @Suppress("DEPRECATION") SmsManager.getSmsManagerForSubscriptionId(subscription)
            else -> @Suppress("DEPRECATION") SmsManager.getDefault()
        }
    }
}
