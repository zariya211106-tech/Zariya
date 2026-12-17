package com.zariya.app.camera

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Rect
import android.util.Log
import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import java.io.File
import java.io.FileOutputStream
import java.nio.FloatBuffer
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

class QrDetector(
    context: Context,
    modelName: String = "ylv26n.onnx",
    private val confThreshold: Float = 0.65f
) {
    companion object {
        private const val TAG = "QrDetector"
        private const val INPUT_SIZE = 640
        private const val QR_CLASS_INDEX = 2
        private const val NUM_OUTPUT_CHANNELS = 7
        private const val PAD_VALUE = 114

        // Suppress duplicate predictions of the same QR code.
        private const val NMS_IOU_THRESHOLD = 0.55f

        // Smooth box jitter only when the new box overlaps the previous one.
        private const val TEMPORAL_MATCH_IOU = 0.20f
        private const val SMOOTHING_NEW_WEIGHT = 0.65f
    }

    private val environment: OrtEnvironment = OrtEnvironment.getEnvironment()
    private val session: OrtSession

    // Accessed by the camera analyzer thread; detectBox is expected to be called
    // serially by the existing analyzer.
    private var previousBox: Rect? = null

    init {
        val modelFile = copyModelFromAssets(context, modelName)
        val options = OrtSession.SessionOptions().apply {
            setIntraOpNumThreads(4)
            setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
        }
        session = environment.createSession(modelFile.absolutePath, options)

        Log.d(TAG, "Model: ${modelFile.absolutePath}")
        Log.d(TAG, "Model bytes: ${modelFile.length()}")
        Log.d(TAG, "Inputs: ${session.inputInfo}")
        Log.d(TAG, "Outputs: ${session.outputInfo}")
        Log.d(TAG, "Input=${INPUT_SIZE}x${INPUT_SIZE}; QR class=$QR_CLASS_INDEX; threshold=$confThreshold")
    }

    private fun copyModelFromAssets(context: Context, modelName: String): File {
        val destination = File(context.cacheDir, modelName)
        val assetSize = context.assets.open(modelName).use { it.available().toLong() }

        if (!destination.exists() || destination.length() != assetSize) {
            context.assets.open(modelName).use { input ->
                FileOutputStream(destination).use { output -> input.copyTo(output) }
            }
        }

        require(destination.exists() && destination.length() > 0L) {
            "Failed to load model from assets: $modelName"
        }
        return destination
    }

    /**
     * Returns the QR bounding box in the coordinate system of the rotated frame.
     * Existing ScanActivity call contract is preserved.
     */
    fun detectBox(bitmap: Bitmap, rotationDegrees: Int): Rect? {
        var rotatedBitmap: Bitmap? = null
        var resizedBitmap: Bitmap? = null
        var letterboxedBitmap: Bitmap? = null

        try {
            rotatedBitmap = if (rotationDegrees % 360 != 0) {
                val matrix = Matrix().apply { postRotate(rotationDegrees.toFloat()) }
                Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
            } else {
                bitmap
            }

            val frameWidth = rotatedBitmap.width
            val frameHeight = rotatedBitmap.height

            // Ultralytics-style aspect-preserving resize and centered 114 padding.
            val scale = min(
                INPUT_SIZE.toFloat() / frameWidth,
                INPUT_SIZE.toFloat() / frameHeight
            )
            val resizedWidth = (frameWidth * scale).roundToInt().coerceIn(1, INPUT_SIZE)
            val resizedHeight = (frameHeight * scale).roundToInt().coerceIn(1, INPUT_SIZE)

            resizedBitmap = Bitmap.createScaledBitmap(
                rotatedBitmap, resizedWidth, resizedHeight, true
            )
            letterboxedBitmap = Bitmap.createBitmap(
                INPUT_SIZE, INPUT_SIZE, Bitmap.Config.ARGB_8888
            )
            val canvas = Canvas(letterboxedBitmap)
            canvas.drawColor(Color.rgb(PAD_VALUE, PAD_VALUE, PAD_VALUE))
            val padLeft = (INPUT_SIZE - resizedWidth) / 2
            val padTop = (INPUT_SIZE - resizedHeight) / 2
            canvas.drawBitmap(
                resizedBitmap,
                padLeft.toFloat(),
                padTop.toFloat(),
                Paint(Paint.FILTER_BITMAP_FLAG)
            )

            val pixels = IntArray(INPUT_SIZE * INPUT_SIZE)
            letterboxedBitmap.getPixels(pixels, 0, INPUT_SIZE, 0, 0, INPUT_SIZE, INPUT_SIZE)
            val inputData = makeInputData(pixels)
            val tensor = OnnxTensor.createTensor(
                environment,
                FloatBuffer.wrap(inputData),
                longArrayOf(1, 3, INPUT_SIZE.toLong(), INPUT_SIZE.toLong())
            )

            try {
                session.run(mapOf("images" to tensor)).use { results ->
                    val output = results.get("output0").orElseThrow {
                        IllegalStateException("Model output 'output0' not found")
                    }.value as Array<Array<FloatArray>>

                    // output0 layout: [1, 7, 8400] = [batch, 4 + 3 classes, candidates]
                    val channels = output[0]
                    require(channels.size == NUM_OUTPUT_CHANNELS) {
                        "Expected $NUM_OUTPUT_CHANNELS output channels; got ${channels.size}"
                    }

                    Log.d(TAG, "FRAME bitmap=${bitmap.width}x${bitmap.height}; rotated=${frameWidth}x${frameHeight}; rotation=$rotationDegrees")
                    Log.d(TAG, "PREPROCESS scale=$scale resized=${resizedWidth}x${resizedHeight}; padLeft=$padLeft padTop=$padTop; padding=${INPUT_SIZE - resizedWidth}x${INPUT_SIZE - resizedHeight}")
                    logOutputDiagnostics(channels, channels[0].size, frameWidth, frameHeight, scale, padLeft, padTop)

                    val rawCandidates = collectCandidates(
                        channels, channels[0].size, frameWidth, frameHeight,
                        scale, padLeft, padTop
                    )
                    val afterNms = applyNms(rawCandidates)
                    val rawBest = afterNms.firstOrNull()?.box
                    val stableBox = smoothWithPrevious(rawBest)

                    if (stableBox == null) {
                        Log.d(TAG, "No QR candidate passed confidence/geometry checks")
                    } else {
                        Log.d(
                            TAG,
                            "DETECTION confidence=${afterNms.firstOrNull()?.score} " +
                                "box=$stableBox size=${stableBox.width()}x${stableBox.height()} " +
                                "center=(${stableBox.exactCenterX()},${stableBox.exactCenterY()}) " +
                                "NMS candidates=${afterNms.size}"
                        )
                    }
                    return stableBox
                }
            } finally {
                tensor.close()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Detection failed", e)
            return null
        } finally {
            if (letterboxedBitmap != null &&
                letterboxedBitmap !== resizedBitmap &&
                letterboxedBitmap !== rotatedBitmap &&
                letterboxedBitmap !== bitmap
            ) letterboxedBitmap.recycle()

            if (resizedBitmap != null &&
                resizedBitmap !== rotatedBitmap &&
                resizedBitmap !== bitmap
            ) resizedBitmap.recycle()

            if (rotatedBitmap != null && rotatedBitmap !== bitmap) {
                rotatedBitmap.recycle()
            }
        }
    }

    private data class Candidate(val box: Rect, val score: Float)

    private fun makeInputData(pixels: IntArray): FloatArray {
        val planeSize = INPUT_SIZE * INPUT_SIZE
        val input = FloatArray(planeSize * 3)
        for (i in pixels.indices) {
            val p = pixels[i]
            input[i] = ((p shr 16) and 0xFF) / 255f
            input[planeSize + i] = ((p shr 8) and 0xFF) / 255f
            input[2 * planeSize + i] = (p and 0xFF) / 255f
        }
        return input
    }

    /**
     * Diagnostic pass over all class channels. This does not change inference or
     * filtering; it shows whether a different class channel is producing the QR-like box.
     */
    private fun logOutputDiagnostics(
        channels: Array<FloatArray>,
        count: Int,
        frameWidth: Int,
        frameHeight: Int,
        scale: Float,
        padLeft: Int,
        padTop: Int
    ) {
        Log.d(TAG, "OUTPUT SHAPE channels=${channels.size}, candidates=$count; coordinate parser assumes xywh in 640x640 letterbox space")
        val classChannelCount = channels.size - 4
        for (classOffset in 0 until classChannelCount) {
            val classChannel = 4 + classOffset
            var maxScore = Float.NEGATIVE_INFINITY
            var maxIndex = -1
            var finiteCount = 0
            for (i in 0 until count) {
                val score = channels[classChannel][i]
                if (score.isFinite()) {
                    finiteCount++
                    if (score > maxScore) {
                        maxScore = score
                        maxIndex = i
                    }
                }
            }
            Log.d(TAG, "CLASS_CHANNEL offset=$classOffset channel=$classChannel finite=$finiteCount maxScore=$maxScore at=$maxIndex")

            val top = (0 until count)
                .asSequence()
                .filter { channels[classChannel][it].isFinite() }
                .sortedByDescending { channels[classChannel][it] }
                .take(5)
                .toList()
            for (i in top) {
                val cx = channels[0][i]
                val cy = channels[1][i]
                val w = channels[2][i]
                val h = channels[3][i]
                val left = cx - w / 2f
                val topY = cy - h / 2f
                val right = cx + w / 2f
                val bottom = cy + h / 2f
                val frameLeft = (left - padLeft) / scale
                val frameTop = (topY - padTop) / scale
                val frameRight = (right - padLeft) / scale
                val frameBottom = (bottom - padTop) / scale
                Log.d(TAG, "TOP classOffset=$classOffset idx=$i score=${channels[classChannel][i]} raw(cx=$cx,cy=$cy,w=$w,h=$h) inputXYXY=($left,$topY,$right,$bottom) frameXYXY=($frameLeft,$frameTop,$frameRight,$frameBottom)")
            }
        }
    }

    private fun collectCandidates(
        channels: Array<FloatArray>,
        count: Int,
        frameWidth: Int,
        frameHeight: Int,
        scale: Float,
        padLeft: Int,
        padTop: Int
    ): List<Candidate> {
        val candidates = ArrayList<Candidate>()
        var belowThreshold = 0
        var nonFiniteScore = 0
        var nonFiniteBox = 0
        var invalidDimensions = 0
        var invertedAfterMapping = 0
        var clippedToZeroArea = 0
        var loggedRejected = 0
        var aboveThreshold = 0

        for (i in 0 until count) {
            val score = channels[4 + QR_CLASS_INDEX][i]
            if (!score.isFinite()) {
                nonFiniteScore++
                continue
            }
            if (score < confThreshold) {
                belowThreshold++
                continue
            }
            aboveThreshold++

            val cx = channels[0][i]
            val cy = channels[1][i]
            val w = channels[2][i]
            val h = channels[3][i]
            if (!cx.isFinite() || !cy.isFinite() || !w.isFinite() || !h.isFinite()) {
                nonFiniteBox++
                if (loggedRejected < 20) {
                    Log.w(TAG, "REJECT idx=$i score=$score reason=NON_FINITE_BOX raw(cx=$cx,cy=$cy,w=$w,h=$h)")
                    loggedRejected++
                }
                continue
            }
            if (w <= 0f || h <= 0f) {
                invalidDimensions++
                if (loggedRejected < 20) {
                    Log.w(TAG, "REJECT idx=$i score=$score reason=NON_POSITIVE_SIZE raw(cx=$cx,cy=$cy,w=$w,h=$h)")
                    loggedRejected++
                }
                continue
            }

            // Current hypothesis: model outputs xywh in 640x640 letterboxed coordinates.
            val left = cx - w / 2f
            val top = cy - h / 2f
            val right = cx + w / 2f
            val bottom = cy + h / 2f
            val frameLeft = (left - padLeft) / scale
            val frameTop = (top - padTop) / scale
            val frameRight = (right - padLeft) / scale
            val frameBottom = (bottom - padTop) / scale

            if (right <= left || bottom <= top) {
                invertedAfterMapping++
                if (loggedRejected < 20) {
                    Log.w(TAG, "REJECT idx=$i score=$score reason=INVERTED_INPUT_BOX inputXYXY=($left,$top,$right,$bottom)")
                    loggedRejected++
                }
                continue
            }

            val x1 = max(0, min(frameWidth, frameLeft.roundToInt()))
            val y1 = max(0, min(frameHeight, frameTop.roundToInt()))
            val x2 = max(0, min(frameWidth, frameRight.roundToInt()))
            val y2 = max(0, min(frameHeight, frameBottom.roundToInt()))
            if (x2 <= x1 || y2 <= y1) {
                clippedToZeroArea++
                if (loggedRejected < 20) {
                    Log.w(TAG, "REJECT idx=$i score=$score reason=ZERO_AREA_AFTER_CLIP raw(cx=$cx,cy=$cy,w=$w,h=$h) inputXYXY=($left,$top,$right,$bottom) frameXYXY=($frameLeft,$frameTop,$frameRight,$frameBottom) clipped=($x1,$y1,$x2,$y2) frame=${frameWidth}x${frameHeight} scale=$scale pad=($padLeft,$padTop)")
                    loggedRejected++
                }
                continue
            }

            val rect = Rect(x1, y1, x2, y2)
            if (candidates.size < 20) {
                Log.d(TAG, "ACCEPT idx=$i score=$score raw(cx=$cx,cy=$cy,w=$w,h=$h) inputXYXY=($left,$top,$right,$bottom) frameXYXY=($frameLeft,$frameTop,$frameRight,$frameBottom) clipped=$rect")
            }
            candidates.add(Candidate(rect, score))
        }

        candidates.sortByDescending { it.score }
        Log.d(TAG, "FILTER SUMMARY QR_CLASS_INDEX=$QR_CLASS_INDEX threshold=$confThreshold total=$count belowThreshold=$belowThreshold nonFiniteScore=$nonFiniteScore aboveThreshold=$aboveThreshold nonFiniteBox=$nonFiniteBox invalidDimensions=$invalidDimensions inverted=$invertedAfterMapping zeroAreaAfterClip=$clippedToZeroArea accepted=${candidates.size}; rejectedExamplesLogged=$loggedRejected")
        Log.d(TAG, "CANDIDATE TOP 10=" + candidates.take(10).joinToString { "score=${it.score},box=${it.box}" })
        return candidates
    }

    private fun applyNms(candidates: List<Candidate>): List<Candidate> {
        if (candidates.size <= 1) return candidates

        val selected = ArrayList<Candidate>()
        for (candidate in candidates) {
            var suppressed = false
            for (kept in selected) {
                if (iou(candidate.box, kept.box) > NMS_IOU_THRESHOLD) {
                    suppressed = true
                    break
                }
            }
            if (!suppressed) selected.add(candidate)
        }
        return selected
    }

    private fun smoothWithPrevious(current: Rect?): Rect? {
        if (current == null) {
            // Do not reuse a stale location after a missed frame: guidance must
            // not steer the user toward an object the detector no longer sees.
            previousBox = null
            return null
        }

        val previous = previousBox
        if (previous == null || iou(previous, current) < TEMPORAL_MATCH_IOU) {
            previousBox = Rect(current)
            return Rect(current)
        }

        val a = 1f - SMOOTHING_NEW_WEIGHT
        val b = SMOOTHING_NEW_WEIGHT
        val smoothed = Rect(
            (previous.left * a + current.left * b).roundToInt(),
            (previous.top * a + current.top * b).roundToInt(),
            (previous.right * a + current.right * b).roundToInt(),
            (previous.bottom * a + current.bottom * b).roundToInt()
        )

        // Ensure the smoothed rectangle remains valid.
        if (smoothed.width() <= 0 || smoothed.height() <= 0) {
            previousBox = Rect(current)
            return Rect(current)
        }

        previousBox = Rect(smoothed)
        return smoothed
    }

    private fun iou(a: Rect, b: Rect): Float {
        val left = max(a.left, b.left)
        val top = max(a.top, b.top)
        val right = min(a.right, b.right)
        val bottom = min(a.bottom, b.bottom)
        val intersection = max(0, right - left).toLong() *
            max(0, bottom - top).toLong()
        if (intersection <= 0L) return 0f

        val areaA = a.width().toLong() * a.height().toLong()
        val areaB = b.width().toLong() * b.height().toLong()
        val union = areaA + areaB - intersection
        return if (union <= 0L) 0f else intersection.toFloat() / union.toFloat()
    }

    fun close() {
        try {
            session.close()
            Log.d(TAG, "ONNX session closed")
        } catch (e: Exception) {
            Log.e(TAG, "Error closing ONNX session", e)
        }
    }
}
