package com.zariya.app.camera

import android.graphics.Rect

class GuidanceEngine {

    companion object {
        private const val X_LEFT = 0.40f
        private const val X_RIGHT = 0.60f
        private const val Y_TOP = 0.40f
        private const val Y_BOTTOM = 0.60f

        private const val TOO_FAR = 0.035f
        private const val TOO_CLOSE = 0.45f
    }

    fun decide(
        boundingBox: Rect?,
        frameWidth: Int,
        frameHeight: Int
    ): Instruction {

        if (boundingBox == null) {
            return Instruction.NOT_FOUND
        }

        if (frameWidth <= 0 || frameHeight <= 0) {
            return Instruction.NOT_FOUND
        }

        val boxWidth = boundingBox.width()
        val boxHeight = boundingBox.height()

        if (boxWidth <= 0 || boxHeight <= 0) {
            return Instruction.NOT_FOUND
        }

        val frameArea =
            frameWidth.toFloat() * frameHeight.toFloat()

        val boxArea =
            boxWidth.toFloat() * boxHeight.toFloat()

        val areaRatio = boxArea / frameArea

        val centerX =
            boundingBox.centerX().toFloat() / frameWidth.toFloat()

        val centerY =
            boundingBox.centerY().toFloat() / frameHeight.toFloat()

        if (areaRatio < TOO_FAR) {
            return Instruction.MOVE_CLOSER
        }

        if (areaRatio > TOO_CLOSE) {
            return Instruction.PULL_BACK
        }

        if (centerX < X_LEFT) {
            return Instruction.MOVE_LEFT
        }

        if (centerX > X_RIGHT) {
            return Instruction.MOVE_RIGHT
        }

        if (centerY < Y_TOP) {
            return Instruction.MOVE_UP
        }

        if (centerY > Y_BOTTOM) {
            return Instruction.MOVE_DOWN
        }

        return Instruction.ALIGNED
    }
}