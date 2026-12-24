package com.xinguang.xinguang_app

import android.app.WallpaperManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RectF
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * 4×1 心语小组件的单层材质渲染器（V3.1）。
 *
 * V3 的问题：三套 XML drawable（外框 + 折射位图 + 高光 overlay）层层叠加，
 * 且采样的是整张壁纸的居中区域而非组件位置，看起来像贴上去的框，不是玻璃。
 * V3.1 改为：
 * - clean 样式：完全透明、无底图无描边，文字颜色随壁纸亮度自适应，
 *   让荣耀 MagicOS / 系统桌面自身的通透材质直接透出；
 * - glass 样式：单点一次性合成「壁纸降采样模糊 → 边缘透镜折射与轻微色散 →
 *   圆角 alpha 裁切」到一张 Bitmap，不再叠加任何 XML 描边或高光框。
 *
 * 说明：荣耀「通透控件 Kit」的 HnGlassEffect 面向应用内 View，桌面 AppWidget
 * 由桌面进程以 RemoteViews 渲染，第三方无法直接注入系统级液态玻璃特效。
 */
data class GlassResult(
    val bitmap: Bitmap?,
    val darkText: Boolean,
)

object GlassWidgetRenderer {

    fun render(
        context: Context,
        widthPx: Int,
        heightPx: Int,
        style: String = "glass",
    ): GlassResult? = try {
        renderInternal(context, widthPx, heightPx, style)
    } catch (_: Throwable) {
        // 壁纸过大、硬件位图或 ROM 限制导致 OOM / 异常时安全降级为透明底
        null
    }

    private fun renderInternal(
        context: Context,
        widthPx: Int,
        heightPx: Int,
        style: String,
    ): GlassResult {
        val w = widthPx.coerceIn(160, 1400)
        val h = heightPx.coerceIn(80, 800)
        val wallpaper = try {
            WallpaperManager.getInstance(context).drawable
        } catch (_: Exception) {
            null
        } ?: return GlassResult(null, false)

        val ownedSrc = drawableToBitmap(wallpaper) ?: return GlassResult(null, false)
        val src: Bitmap
        val cropped = centerCrop(ownedSrc, w, h)
        src = cropped
        if (ownedSrc != src) ownedSrc.recycle()

        val sample = Bitmap.createScaledBitmap(src, 24, 12, true)
        val darkText = averageLuma(sample) >= 148f
        sample.recycle()

        if (style == "clean") {
            if (!src.isRecycled) src.recycle()
            return GlassResult(null, darkText)
        }

        val smallW = max(24, w / 5)
        val smallH = max(14, h / 5)
        val small = Bitmap.createScaledBitmap(src, smallW, smallH, true)
        val blurred = stackBlur(small, max(5, smallW / 8))

        val outW = (w / 2).coerceIn(160, 640)
        val outH = (h / 2).coerceIn(60, 320)
        val up = Bitmap.createScaledBitmap(blurred, outW, outH, true)
        val refracted = refract(up, darkText, isHonor = isHonorOrHuawei(context))
        val result = roundCorners(refracted)

        if (!src.isRecycled) src.recycle()
        if (small != blurred && !small.isRecycled) small.recycle()
        if (blurred != up && !blurred.isRecycled) blurred.recycle()
        if (up != refracted && !up.isRecycled) up.recycle()
        if (refracted != result && !refracted.isRecycled) refracted.recycle()
        return GlassResult(result, darkText)
    }

    private fun isHonorOrHuawei(context: Context): Boolean {
        val maker = Build.MANUFACTURER.orEmpty()
        if (maker.equals("HONOR", true) || maker.equals("HUAWEI", true)) return true
        return try {
            context.packageManager.hasSystemFeature("com.hihonor.software.honorcards")
        } catch (_: Exception) {
            false
        }
    }

    private fun drawableToBitmap(drawable: Drawable): Bitmap? {
        if (drawable is BitmapDrawable && drawable.bitmap != null) {
            val bmp = drawable.bitmap
            if (bmp.isRecycled) return null
            // HARDWARE 位图不可 copy()，必须绘制到软件位图；统一 ARGB_8888 避免配置不兼容
            if (bmp.config == Bitmap.Config.HARDWARE) {
                val out = Bitmap.createBitmap(bmp.width, bmp.height, Bitmap.Config.ARGB_8888)
                Canvas(out).drawBitmap(bmp, 0f, 0f, null)
                return out
            }
            return bmp.copy(Bitmap.Config.ARGB_8888, true)
        }
        val scale = (2048f / maxOf(
            1,
            drawable.intrinsicWidth.coerceAtLeast(1),
            drawable.intrinsicHeight.coerceAtLeast(1),
        )).coerceAtMost(1f)
        val w = (drawable.intrinsicWidth * scale).roundToInt().coerceIn(1, 2048)
        val h = (drawable.intrinsicHeight * scale).roundToInt().coerceIn(1, 2048)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        drawable.setBounds(0, 0, w, h)
        drawable.draw(canvas)
        return bmp
    }

    private fun centerCrop(src: Bitmap, targetW: Int, targetH: Int): Bitmap {
        val srcRatio = src.width.toFloat() / src.height
        val dstRatio = targetW.toFloat() / targetH
        val (cropW, cropH) = if (srcRatio > dstRatio) {
            val cw = (src.height * dstRatio).roundToInt().coerceIn(1, src.width)
            cw to src.height
        } else {
            val ch = (src.width / dstRatio).roundToInt().coerceIn(1, src.height)
            src.width to ch
        }
        val left = (src.width - cropW) / 2
        val top = (src.height - cropH) / 2
        return Bitmap.createBitmap(src, left, top, cropW, cropH)
    }

    private fun averageLuma(src: Bitmap): Float {
        val pixels = IntArray(src.width * src.height)
        src.getPixels(pixels, 0, src.width, 0, 0, src.width, src.height)
        var sum = 0f
        for (p in pixels) {
            sum += 0.299f * ((p shr 16) and 0xFF) +
                0.587f * ((p shr 8) and 0xFF) +
                0.114f * (p and 0xFF)
        }
        return sum / max(1, pixels.size)
    }

    /** 三趟盒式模糊近似高斯模糊，纯图像算法、无外部依赖。 */
    private fun stackBlur(src: Bitmap, radius: Int): Bitmap {
        val w = src.width
        val h = src.height
        val pixels = IntArray(w * h)
        src.getPixels(pixels, 0, w, 0, 0, w, h)
        val r = radius.coerceIn(1, 40)
        val div = r * 2 + 1

        var current = pixels
        current = boxBlurHorizontal(current, w, h, r, div)
        current = boxBlurVertical(current, w, h, r, div)
        current = boxBlurHorizontal(current, w, h, (r * 0.8f).roundToInt().coerceIn(1, r), div)
        current = boxBlurVertical(current, w, h, (r * 0.8f).roundToInt().coerceIn(1, r), div)

        val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        out.setPixels(current, 0, w, 0, 0, w, h)
        return out
    }

    private fun boxBlurHorizontal(
        src: IntArray, w: Int, h: Int, r: Int, div: Int,
    ): IntArray {
        val out = IntArray(src.size)
        for (y in 0 until h) {
            val row = y * w
            var sumR = 0; var sumG = 0; var sumB = 0
            for (i in -r..r) {
                val p = src[row + i.coerceIn(0, w - 1)]
                sumR += (p shr 16) and 0xFF
                sumG += (p shr 8) and 0xFF
                sumB += p and 0xFF
            }
            for (x in 0 until w) {
                out[row + x] = (0xFF shl 24) or
                    ((sumR / div) shl 16) or
                    ((sumG / div) shl 8) or
                    (sumB / div)
                val outIdx = (x - r).coerceIn(0, w - 1)
                val inIdx = (x + r + 1).coerceIn(0, w - 1)
                val po = src[row + outIdx]
                val pi = src[row + inIdx]
                sumR += ((pi shr 16) and 0xFF) - ((po shr 16) and 0xFF)
                sumG += ((pi shr 8) and 0xFF) - ((po shr 8) and 0xFF)
                sumB += (pi and 0xFF) - (po and 0xFF)
            }
        }
        return out
    }

    private fun boxBlurVertical(
        src: IntArray, w: Int, h: Int, r: Int, div: Int,
    ): IntArray {
        val out = IntArray(src.size)
        for (x in 0 until w) {
            var sumR = 0; var sumG = 0; var sumB = 0
            for (i in -r..r) {
                val p = src[i.coerceIn(0, h - 1) * w + x]
                sumR += (p shr 16) and 0xFF
                sumG += (p shr 8) and 0xFF
                sumB += p and 0xFF
            }
            for (y in 0 until h) {
                out[y * w + x] = (0xFF shl 24) or
                    ((sumR / div) shl 16) or
                    ((sumG / div) shl 8) or
                    (sumB / div)
                val outIdx = (y - r).coerceIn(0, h - 1) * w + x
                val inIdx = (y + r + 1).coerceIn(0, h - 1) * w + x
                val po = src[outIdx]
                val pi = src[inIdx]
                sumR += ((pi shr 16) and 0xFF) - ((po shr 16) and 0xFF)
                sumG += ((pi shr 8) and 0xFF) - ((po shr 8) and 0xFF)
                sumB += (pi and 0xFF) - (po and 0xFF)
            }
        }
        return out
    }

    /** 边缘向心折射 + 轻微色散；按文字明暗只做极轻对比度调整，不画任何边框。 */
    private fun refract(src: Bitmap, darkText: Boolean, isHonor: Boolean): Bitmap {
        val w = src.width
        val h = src.height
        val pixels = IntArray(w * h)
        src.getPixels(pixels, 0, w, 0, 0, w, h)
        val out = IntArray(pixels.size)
        val disp = (max(w, h) * 0.06f).roundToInt().coerceIn(2, 10)
        val cx = (w - 1) / 2f
        val cy = (h - 1) / 2f
        val rx = max(1f, cx)
        val ry = max(1f, cy)
        // 荣耀设备上让系统桌面材质更多透出，磨砂更轻
        val veil = if (isHonor) 0.07f else 0.12f
        val tint = if (darkText) 255 else 12

        for (y in 0 until h) {
            val ny = (y - cy) / ry
            for (x in 0 until w) {
                val nx = (x - cx) / rx
                val edge = max(abs(nx), abs(ny))
                val strength = ((edge - 0.45f) / 0.55f).coerceIn(0f, 1f)
                val shiftX = (nx * strength * disp).roundToInt()
                val shiftY = (ny * strength * disp).roundToInt()
                val sx = (x - shiftX).coerceIn(0, w - 1)
                val sy = (y - shiftY).coerceIn(0, h - 1)
                val fringe = if (strength > 0.4f) 1 else 0

                val center = pixels[sy * w + sx]
                val redSample = pixels[sy * w + (sx + fringe).coerceIn(0, w - 1)]
                val blueSample = pixels[sy * w + (sx - fringe).coerceIn(0, w - 1)]
                var r = (redSample shr 16) and 0xFF
                var g = (center shr 8) and 0xFF
                var b = blueSample and 0xFF

                r = (r * (1 - veil) + tint * veil).roundToInt().coerceIn(0, 255)
                g = (g * (1 - veil) + tint * veil).roundToInt().coerceIn(0, 255)
                b = (b * (1 - veil) + tint * veil).roundToInt().coerceIn(0, 255)
                out[y * w + x] = (0xFF shl 24) or (r shl 16) or (g shl 8) or b
            }
        }
        val result = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        result.setPixels(out, 0, w, 0, 0, w, h)
        return result
    }

    /** 在单张位图内裁出圆角 alpha，边缘干净、无叠加描边。 */
    private fun roundCorners(src: Bitmap): Bitmap {
        val radius = (minOf(src.width, src.height) * 0.22f).coerceIn(10f, 40f)
        val out = Bitmap.createBitmap(src.width, src.height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val path = Path()
        path.addRoundRect(
            RectF(0f, 0f, src.width.toFloat(), src.height.toFloat()),
            radius,
            radius,
            Path.Direction.CW,
        )
        paint.color = 0xFFFFFFFF.toInt()
        canvas.drawPath(path, paint)
        paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
        canvas.drawBitmap(src, 0f, 0f, paint)
        paint.xfermode = null
        return out
    }
}
