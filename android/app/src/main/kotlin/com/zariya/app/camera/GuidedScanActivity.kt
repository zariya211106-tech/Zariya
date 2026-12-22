package com.zariya.app.camera

import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageFormat
import android.graphics.Rect
import android.graphics.YuvImage
import android.os.Build
import android.os.Bundle
import android.os.VibrationEffect
import android.os.Vibrator
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.view.MotionEvent
import android.util.Log
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import androidx.camera.core.CameraSelector
import androidx.camera.core.ExperimentalGetImage
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.zariya.app.R
import com.zariya.app.sos.SosManager
import com.zariya.app.sos.SosTapHoldDetector
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.common.InputImage
import java.io.ByteArrayOutputStream
import java.net.URLDecoder
import java.util.Locale
import java.util.concurrent.Executors

@ExperimentalGetImage
class GuidedScanActivity : AppCompatActivity() {

    private var cameraProvider: ProcessCameraProvider? = null
    private var isLocked = false

    private var steadyCount = 0
    private var stableCount = 0
    private var notFoundCount = 0

    private var lastInstruction: Instruction? = null
    private var lastSpeechTime = 0L

    private var isDecoding = false

    private lateinit var tts: TextToSpeech
    private lateinit var guidanceEngine: GuidanceEngine
    /** Loaded in the background: building the ONNX session takes a moment, and doing it on the
     *  main thread froze this screen as it opened. Frames are skipped until it is ready. */
    @Volatile
    private var qrDetector: QrDetector? = null
    @Volatile
    private var destroyed = false

    /** Spoken once the voice is ready (from Flutter, in the app's language). */
    private var introText = ""
    private var notPaymentText = ""

    /** Guidance waits until the intro has been spoken in full. */
    @Volatile
    private var introSpeaking = true
    private var lastRejectedQr: String? = null
    private var lastRejectedAt = 0L

    private lateinit var sosDetector: SosTapHoldDetector

    private val cameraExecutor =
        Executors.newSingleThreadExecutor()

    companion object {
        private const val CAMERA_REQUEST = 100
        private const val TAG = "ScanActivity"
        const val EXTRA_QR = "qr_value"
        const val EXTRA_MERCHANT_NAME = "merchant_name"
        const val EXTRA_INTRO = "intro"
        const val EXTRA_NOT_PAYMENT_QR = "not_payment_qr"
        private const val INTRO_UTTERANCE = "intro"
        private const val INTRO_MAX_MS = 6000L
        private const val REPEAT_NOT_PAYMENT_MS = 4000L

        /** Same rule as parseUpiQr in lib/scanner/upi_qr.dart. */
        private val VPA = Regex("^[a-zA-Z0-9._-]{2,256}@[a-zA-Z][a-zA-Z0-9.-]{1,63}$")

        fun isUpiPaymentQr(text: String): Boolean {
            val raw = text.trim()
            val queryStart = raw.indexOf('?')
            if (queryStart < 0) return false
            val address = raw.substring(0, queryStart).lowercase(Locale.ROOT)
            if (address != "upi://pay" && address != "upi://pay/") return false
            val pa = raw.substring(queryStart + 1).split("&")
                .firstOrNull { it.substringBefore('=').equals("pa", ignoreCase = true) && it.contains('=') }
                ?.substringAfter('=')
                ?.let { try { URLDecoder.decode(it, "UTF-8") } catch (_: Exception) { it } }
                ?.trim()
                ?: return false
            return VPA.matches(pa)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_guided_scan)

        guidanceEngine = GuidanceEngine()
        introText = intent.getStringExtra(EXTRA_INTRO).orEmpty()
        notPaymentText = intent.getStringExtra(EXTRA_NOT_PAYMENT_QR).orEmpty()
        sosDetector = SosTapHoldDetector(this) {
            if (SosManager.trigger(this)) SosManager.buzz(this)
        }

        Thread {
            val detector = try {
                QrDetector(this, "ylv26n.onnx")
            } catch (e: Exception) {
                Log.e(TAG, "Could not load the QR model", e)
                null
            }
            if (destroyed) detector?.close() else qrDetector = detector
        }.start()

        tts = TextToSpeech(this) { status ->
            if (status == TextToSpeech.SUCCESS) {
                tts.language = Locale("en", "IN")
                speakIntro()
            } else {
                introSpeaking = false
            }
        }

        checkCameraPermission()
    }

    /** Watches every touch for the hidden SOS gesture, without taking any away. */
    override fun dispatchTouchEvent(event: MotionEvent): Boolean {
        sosDetector.onTouchEvent(event)
        return super.dispatchTouchEvent(event)
    }

    private fun speakIntro() {
        if (introText.isBlank()) {
            introSpeaking = false
            return
        }
        tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) {}
            override fun onDone(utteranceId: String?) {
                if (utteranceId == INTRO_UTTERANCE) introSpeaking = false
            }
            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) {
                if (utteranceId == INTRO_UTTERANCE) introSpeaking = false
            }
        })
        tts.speak(introText, TextToSpeech.QUEUE_FLUSH, null, INTRO_UTTERANCE)
        // In case the engine never reports the end.
        android.os.Handler(mainLooper).postDelayed({ introSpeaking = false }, INTRO_MAX_MS)
    }

    /** A QR code was read but it isn't a UPI payment code: say so, and keep scanning. */
    private fun rejectQr(code: String) {
        val now = System.currentTimeMillis()
        if (code == lastRejectedQr && now - lastRejectedAt < REPEAT_NOT_PAYMENT_MS) return
        lastRejectedQr = code
        lastRejectedAt = now
        if (notPaymentText.isBlank() || !::tts.isInitialized) return
        runOnUiThread {
            tts.speak(notPaymentText, TextToSpeech.QUEUE_FLUSH, null, null)
        }
        // Don't talk over it with guidance.
        lastSpeechTime = now + 3000L
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(
            requestCode,
            permissions,
            grantResults
        )

        if (requestCode == CAMERA_REQUEST) {
            if (
                grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            ) {
                startCamera()
            } else {
                Toast.makeText(
                    this,
                    "Camera permission required",
                    Toast.LENGTH_LONG
                ).show()
            }
        }
    }

    private fun checkCameraPermission() {

        if (ContextCompat.checkSelfPermission(this, android.Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this, arrayOf(android.Manifest.permission.CAMERA), CAMERA_REQUEST)
        } else {
            startCamera()
        }
    }

    private fun startCamera() {

        val previewView =
            findViewById<PreviewView>(R.id.previewView)

        val cameraProviderFuture =
            ProcessCameraProvider.getInstance(this)

        cameraProviderFuture.addListener({

            val provider = cameraProviderFuture.get()
            this.cameraProvider = provider
            val cameraProvider = provider

            val preview =
                Preview.Builder()
                    .build()
                    .also {
                        it.setSurfaceProvider(
                            previewView.surfaceProvider
                        )
                    }

            val analysis =
                ImageAnalysis.Builder()
                    .setBackpressureStrategy(
                        ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST
                    )
                    .build()

            val scanner =
                BarcodeScanning.getClient()

            analysis.setAnalyzer(cameraExecutor) { imageProxy ->

                val detector = qrDetector
                if (isLocked || detector == null) {
                    imageProxy.close()
                    return@setAnalyzer
                }

                val mediaImage =
                    imageProxy.image

                if (mediaImage == null) {
                    imageProxy.close()
                    return@setAnalyzer
                }

                val rotationDegrees =
                    imageProxy.imageInfo.rotationDegrees

                val rotated =
                    rotationDegrees == 90 ||
                            rotationDegrees == 270

                val frameWidth =
                    if (rotated)
                        imageProxy.height
                    else
                        imageProxy.width

                val frameHeight =
                    if (rotated)
                        imageProxy.width
                    else
                        imageProxy.height

                val bitmap =
                    imageProxyToBitmap(imageProxy)

                if (bitmap == null) {
                    imageProxy.close()
                    return@setAnalyzer
                }

                // --------------------------------
                // YOLO
                // --------------------------------

                val detectedBox: Rect? =
                    try {
                        detector.detectBox(
                            bitmap,
                            rotationDegrees
                        )
                    } catch (e: Exception) {

                        Log.e(
                            TAG,
                            "YOLO detection failed",
                            e
                        )

                        null
                    }

                Log.d(
                    TAG,
                    "Frame=${frameWidth}x${frameHeight}, " +
                            "rotation=$rotationDegrees, " +
                            "box=$detectedBox"
                )

                // --------------------------------
                // GUIDANCE
                // --------------------------------

                val instruction =
                    guidanceEngine.decide(
                        detectedBox,
                        frameWidth,
                        frameHeight
                    )

                Log.d(
                    TAG,
                    "GUIDANCE: instruction=$instruction " +
                            "box=$detectedBox"
                )

                // --------------------------------
                // NOT FOUND
                // --------------------------------

                if (
                    instruction ==
                    Instruction.NOT_FOUND
                ) {

                    notFoundCount++

                    if (notFoundCount >= 5) {
                        speak("QR not found")
                    }

                    imageProxy.close()
                    return@setAnalyzer

                } else {
                    notFoundCount = 0
                }

                // --------------------------------
                // ML KIT HANDOFF
                //
                // Once YOLO says ALIGNED,
                // continuously give frames to ML Kit
                // until ML Kit actually decodes.
                //
                // IMPORTANT:
                // imageProxy is NOT closed here.
                // It stays alive until ML Kit finishes.
                // --------------------------------

                if (
                    instruction ==
                    Instruction.ALIGNED &&
                    !isDecoding
                ) {

                    isDecoding = true

                    Log.d(
                        TAG,
                        "ALIGNED -> handing frame to ML Kit"
                    )

                    val mlImage =
                        InputImage.fromMediaImage(
                            mediaImage,
                            rotationDegrees
                        )

                    scanner.process(mlImage)
                        .addOnSuccessListener { barcodes ->

                            val code =
                                barcodes
                                    .firstOrNull {
                                        !it.rawValue.isNullOrEmpty()
                                    }
                                    ?.rawValue

                            if (!code.isNullOrEmpty() && !isUpiPaymentQr(code)) {
                                Log.d(TAG, "QR is not a UPI payment code")
                                rejectQr(code)
                            } else if (!code.isNullOrEmpty()) {

                                Log.d(
                                    TAG,
                                    "QR DECODED: $code"
                                )

                                isLocked = true

                                vibrate()

                                // Extract merchant/payee name from QR data
                                val merchantName = extractMerchantName(code)

                                // Return to MainActivity which will announce the merchant name
                                val resultIntent =
                                    Intent().apply {
                                        putExtra(
                                            "qr_value",
                                            code
                                        )
                                        putExtra(
                                            "merchant_name",
                                            merchantName
                                        )
                                    }

                                // Small delay before finishing activity
                                android.os.Handler(android.os.Looper.getMainLooper())
                                    .postDelayed({
                                        runOnUiThread {
                                            setResult(
                                                RESULT_OK,
                                                resultIntent
                                            )
                                            finish()
                                        }
                                    }, 500L)
                            }
                        }
                        .addOnFailureListener { e ->

                            Log.e(
                                TAG,
                                "ML Kit decoding failed",
                                e
                            )
                        }
                        .addOnCompleteListener {

                            isDecoding = false

                            // The ImageProxy belongs to this
                            // ML Kit request, so close it only now.
                            imageProxy.close()
                        }

                    return@setAnalyzer
                }

                // --------------------------------
                // ALIGNED STABILITY
                // --------------------------------

                if (
                    instruction ==
                    Instruction.ALIGNED
                ) {

                    steadyCount++

                } else {

                    steadyCount = 0
                }

                // --------------------------------
                // INSTRUCTION STABILITY
                // --------------------------------

                if (
                    instruction ==
                    lastInstruction
                ) {
                    stableCount++
                } else {
                    stableCount = 1
                }

                lastInstruction = instruction

                if (
                    stableCount >= 3 &&
                    !isLocked
                ) {
                    // Speak guidance in the current language
                    val guidanceText = when (instruction) {
                        Instruction.MOVE_LEFT -> "Move left"
                        Instruction.MOVE_RIGHT -> "Move right"
                        Instruction.MOVE_UP -> "Move up"
                        Instruction.MOVE_DOWN -> "Move down"
                        Instruction.MOVE_CLOSER -> "Move closer"
                        Instruction.PULL_BACK -> "Move back"
                        Instruction.ALIGNED -> "Hold steady"
                        Instruction.NOT_FOUND -> "QR not found"
                    }
                    speak(guidanceText)
                }

                imageProxy.close()
            }

            val cameraSelector =
                CameraSelector.DEFAULT_BACK_CAMERA

            cameraProvider.unbindAll()

            cameraProvider.bindToLifecycle(
                this,
                cameraSelector,
                preview,
                analysis
            )

        }, ContextCompat.getMainExecutor(this))
    }

    // ============================================================
    // IMAGE CONVERSION
    // ============================================================

    private fun imageProxyToBitmap(
        imageProxy: ImageProxy
    ): Bitmap? {

        val nv21 =
            yuv420ToNv21(imageProxy)
                ?: return null

        val yuvImage =
            YuvImage(
                nv21,
                ImageFormat.NV21,
                imageProxy.width,
                imageProxy.height,
                null
            )

        val outputStream =
            ByteArrayOutputStream()

        yuvImage.compressToJpeg(
            Rect(
                0,
                0,
                imageProxy.width,
                imageProxy.height
            ),
            90,
            outputStream
        )

        val imageBytes =
            outputStream.toByteArray()

        return BitmapFactory.decodeByteArray(
            imageBytes,
            0,
            imageBytes.size
        )
    }

    // ============================================================
    // YUV420 -> NV21
    // ============================================================

    private fun yuv420ToNv21(
        image: ImageProxy
    ): ByteArray? {

        if (
            image.format !=
            ImageFormat.YUV_420_888
        ) {
            return null
        }

        val width = image.width
        val height = image.height

        val yPlane = image.planes[0]
        val uPlane = image.planes[1]
        val vPlane = image.planes[2]

        val yBuffer =
            yPlane.buffer.duplicate()

        val uBuffer =
            uPlane.buffer.duplicate()

        val vBuffer =
            vPlane.buffer.duplicate()

        val output =
            ByteArray(
                width * height +
                        width * height / 2
            )

        var outputIndex = 0

        // Y

        val yRowStride =
            yPlane.rowStride

        val yPixelStride =
            yPlane.pixelStride

        for (row in 0 until height) {

            val rowStart =
                yBuffer.position()

            for (col in 0 until width) {

                val index =
                    rowStart +
                            col * yPixelStride

                output[outputIndex++] =
                    yBuffer.get(index)
            }

            yBuffer.position(
                minOf(
                    rowStart + yRowStride,
                    yBuffer.limit()
                )
            )
        }

        // VU

        val chromaHeight =
            height / 2

        val chromaWidth =
            width / 2

        val uRowStride =
            uPlane.rowStride

        val vRowStride =
            vPlane.rowStride

        val uPixelStride =
            uPlane.pixelStride

        val vPixelStride =
            vPlane.pixelStride

        for (row in 0 until chromaHeight) {

            val uRowStart =
                uBuffer.position() +
                        row * uRowStride

            val vRowStart =
                vBuffer.position() +
                        row * vRowStride

            for (col in 0 until chromaWidth) {

                val uIndex =
                    uRowStart +
                            col * uPixelStride

                val vIndex =
                    vRowStart +
                            col * vPixelStride

                output[outputIndex++] =
                    vBuffer.get(vIndex)

                output[outputIndex++] =
                    uBuffer.get(uIndex)
            }
        }

        return output
    }

    // ============================================================
    // VIBRATION
    // ============================================================

    private fun vibrate() {

        val vibrator =
            getSystemService(
                VIBRATOR_SERVICE
            ) as Vibrator

        if (
            Build.VERSION.SDK_INT >=
            Build.VERSION_CODES.O
        ) {

            val effect =
                VibrationEffect.createOneShot(
                    150,
                    VibrationEffect.DEFAULT_AMPLITUDE
                )

            vibrator.vibrate(effect)

        } else {

            @Suppress("DEPRECATION")
            vibrator.vibrate(150)
        }
    }

    // ============================================================
    // TEXT TO SPEECH
    // ============================================================

    private fun speak(text: String) {

        val now =
            System.currentTimeMillis()

        val minGap =
            when (text) {
                "QR Locked" -> 3000L
                "QR not found" -> 2000L
                else -> 1200L
            }

        if (introSpeaking) return

        if (
            text != "QR Locked" &&
            now - lastSpeechTime < minGap
        ) {
            return
        }

        if (::tts.isInitialized) {

            runOnUiThread {

                tts.speak(
                    text,
                    TextToSpeech.QUEUE_FLUSH,
                    null,
                    null
                )
            }

            lastSpeechTime = now
        }
    }

    // ============================================================
    // MERCHANT NAME EXTRACTION FROM QR
    // ============================================================

    /**
     * Extracts a human-readable merchant/payee name from a scanned QR code string.
     *
     * Handles three formats:
     *  1. **UPI QR URI** — `upi://pay?pa=abc@bank&pn=Merchant+Name&am=...`
     *     → extracts and URL-decodes the `pn` (payee name) parameter
     *  2. **URL** — `https://pay.example.com/...`
     *     → uses the registered domain name (e.g. "example.com")
     *  3. **Plain text** — raw string (e.g. shop name)
     *     → returns first 40 characters, trimmed
     *
     * Returns an empty string if no meaningful name can be extracted.
     */
    private fun extractMerchantName(qrData: String): String {
        val trimmed = qrData.trim()

        // ── UPI QR format: upi://pay?pa=...&pn=...&... ──────────────────────
        if (trimmed.startsWith("upi://", ignoreCase = true)) {
            // Extract the query string after the '?'
            val queryStart = trimmed.indexOf('?')
            if (queryStart != -1) {
                val queryString = trimmed.substring(queryStart + 1)
                // Parse key=value pairs split by '&'
                for (param in queryString.split("&")) {
                    val eqIdx = param.indexOf('=')
                    if (eqIdx != -1) {
                        val key   = param.substring(0, eqIdx).trim()
                        val value = param.substring(eqIdx + 1).trim()
                        if (key.equals("pn", ignoreCase = true) && value.isNotBlank()) {
                            // URL-decode "+" → space and %XX sequences
                            val decoded = try {
                                URLDecoder.decode(value.replace("+", " "), "UTF-8")
                            } catch (_: Exception) {
                                value.replace("+", " ")
                            }
                            val name = decoded.trim()
                            if (name.isNotBlank()) {
                                Log.d(TAG, "Merchant name from UPI pn param: $name")
                                return name.toTitleCase()
                            }
                        }
                    }
                }

                // If pn not found, try to extract from pa (payee address) like "shopname@upi"
                for (param in queryString.split("&")) {
                    val eqIdx = param.indexOf('=')
                    if (eqIdx != -1) {
                        val key   = param.substring(0, eqIdx).trim()
                        val value = param.substring(eqIdx + 1).trim()
                        if (key.equals("pa", ignoreCase = true) && value.isNotBlank()) {
                            // Extract the part before @
                            val atIdx = value.indexOf('@')
                            val namePart = if (atIdx > 0) value.substring(0, atIdx) else value
                            val decoded = try {
                                URLDecoder.decode(namePart.replace("+", " "), "UTF-8")
                            } catch (_: Exception) { namePart }
                            if (decoded.isNotBlank()) {
                                Log.d(TAG, "Merchant name from UPI pa param: $decoded")
                                return decoded.trim().toTitleCase()
                            }
                        }
                    }
                }
            }
            return ""
        }

        // ── HTTP/HTTPS URL ───────────────────────────────────────────────────
        if (trimmed.startsWith("http://", ignoreCase = true) ||
            trimmed.startsWith("https://", ignoreCase = true)) {
            return try {
                val url  = java.net.URL(trimmed)
                val host = url.host ?: return ""
                // Strip "www." prefix
                val domain = if (host.startsWith("www.", ignoreCase = true))
                    host.substring(4) else host
                // Take only the registered domain (first segment before first dot from right)
                val parts  = domain.split(".")
                val name   = if (parts.size >= 2) parts[parts.size - 2] else parts.firstOrNull() ?: ""
                Log.d(TAG, "Merchant name from URL host: $name")
                name.toTitleCase()
            } catch (_: Exception) { "" }
        }

        // ── Plain text — use as-is (capped at 40 chars for clean TTS) ────────
        return if (trimmed.length <= 40) {
            trimmed.toTitleCase()
        } else {
            trimmed.substring(0, 40).trimEnd().toTitleCase()
        }
    }

    /** Title-case every word in a string (e.g. "hello world" → "Hello World"). */
    private fun String.toTitleCase(): String =
        split(" ").joinToString(" ") { word ->
            if (word.isNotEmpty()) word[0].uppercaseChar() + word.substring(1).lowercase()
            else word
        }

    // ============================================================
    // CLEANUP
    // ============================================================

    override fun onDestroy() {

        super.onDestroy()
        destroyed = true
        sosDetector.cancel()

        cameraExecutor.shutdown()

        qrDetector?.close()
        qrDetector = null

        if (::tts.isInitialized) {
            tts.stop()
            tts.shutdown()
        }
    }
}
