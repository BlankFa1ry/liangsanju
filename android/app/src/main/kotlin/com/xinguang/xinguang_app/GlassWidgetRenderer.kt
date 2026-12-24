package com.xinguang.xinguang_app

import android.app.WallpaperManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * 桌面小组件的「真折射模糊」渲染器。
 *
 * 与旧版用手绘渐变假装玻璃不同，这里实际读取设备当前壁纸：
 * 1. 按组件宽高比居中裁切壁纸；
 * 2. 降采样后做三趟盒式模糊（近似高斯模糊，与 ANEW 无关，纯图像算法）；
 * 3. 放大并在边缘做向心采样位移（透镜折射）+ 轻微 RGB 色散；
 * 4. 叠加磨砂白雾与顶部高光，使白色文字在任意壁纸上都清晰。
 *
 * 最终以 Bitmap 交给 RemoteViews.setBitmap，不受 FileProvider 跨应用读权限限制，
 * 输出尺寸控制在组件实际尺寸一半以内，避免 Binder 事务超限。
 */
object GlassWidgetRenderer {

    fun render(context: Context, widthPx: Int, heightPx: Int): Bitmap? {
        val w = widthPx.coerceIn(160, 1400)
        val h = heightPx.coerceIn(80, 800)
        val wallpaper = try {
            WallpaperManager.getInstance(context).drawable
        } catch (_: Exception) {
            null
        } ?: return null

        val src = drawableToBitmap(wallpaper) ?: return null
        val cropped = centerCrop(src, w, h)
        val smallW = max(20, w / 5)
        val smallH = max(12, h / 5)
        val small = Bitmap.createScaledBitmap(cropped, smallW, smallH, true)
        val blurred = stackBlur(small, max(4, smallW / 10))
        val outW = (w / 2).coerceIn(160, 640)
        val outH = (h / 2).coerceIn(60, 320)
        val up = Bitmap.createScaledBitmap(blurred, outW, outH, true)
        val result = refract(up)

        if (cropped != src) cropped.recycle()
        if (small != blurred) small.recycle()
        if (up != result) up.recycle()
        return result
    }

    private fun drawableToBitmap(drawable: Drawable): Bitmap? {
        if (drawable is BitmapDrawable && drawable.bitmap != null) {
            return drawable.bitmap
        }
        val w = drawable.intrinsicWidth.coerceIn(1, 2048)
        val h = drawable.intrinsicHeight.coerceIn(1, 2048)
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

    /** Mario Klingenmann 三趟盒式模糊，接近高斯模糊且无外部依赖。 */
    private fun stackBlur(src: Bitmap, radius: Int): Bitmap {
        val w = src.width
        val h = src.height
        val pixels = IntArray(w * h)
        src.getPixels(pixels, 0, w, 0, 0, w, h)
        val r = radius.coerceIn(1, 40)
        val div = r * 2 + 1

        var current = pixels
        // 水平 → 垂直 → 水平 + 垂直，三趟叠加使边缘平滑
        current = boxBlurHorizontal(current, w, h, r, div)
        current = boxBlurVertical(current, w, h, r, div)
        current = boxBlurHorizontal(current, w, h, r, div)
        current = boxBlurVertical(current, w, h, r, div)
        current = boxBlurHorizontal(current, w, h, (r * 0.6f).roundToInt().coerceIn(1, r), div)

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

    /** 边缘透镜折射 + 色散 + 磨砂白雾 + 顶部高光。 */
    private fun refract(src: Bitmap): Bitmap {
        val w = src.width
        val h = src.height
        val pixels = IntArray(w * h)
        src.getPixels(pixels, 0, w, 0, 0, w, h)
        val out = IntArray(pixels.size)
        val disp = (max(w, h) * 0.055f).roundToInt().coerceIn(2, 10)
        val cx = (w - 1) / 2f
        val cy = (h - 1) / 2f
        val rx = max(1f, cx)
        val ry = max(1f, cy)

        for (y in 0 until h) {
            val ny = (y - cy) / ry
            for (x in 0 until w) {
                val nx = (x - cx) / rx
                val edge = max(abs(nx), abs(ny))
                val strength = ((edge - 0.5f) / 0.5f).coerceIn(0f, 1f)
                val shiftX = (nx * strength * disp).roundToInt()
                val shiftY = (ny * strength * disp).roundToInt()
                val sx = (x - shiftX).coerceIn(0, w - 1)
                val sy = (y - shiftY).coerceIn(0, h - 1)
                val fringe = if (strength > 0.35f) 1 else 0

                val center = pixels[sy * w + sx]
                val redSample = pixels[sy * w + (sx + fringe).coerceIn(0, w - 1)]
                val blueSample = pixels[sy * w + (sx - fringe).coerceIn(0, w - 1)]
                var r = (redSample shr 16) and 0xFF
                val g = (center shr 8) and 0xFF
                var b = blueSample and 0xFF

                // 磨砂白雾 + 顶部斜向高光，保证白字对比度
                val frost = 0.16f + 0.14f * (1f - y / max(1, h - 1).toFloat())
                r = (r * (1 - frost) + 255 * frost).roundToInt().coerceIn(0, 255)
                val gOut = (g * (1 - frost) + 255 * frost).roundToInt().coerceIn(0, 255)
                b = (b * (1 - frost) + 255 * frost).roundToInt().coerceIn(0, 255)
                out[y * w + x] = (0xFF shl 24) or (r shl 16) or (gOut shl 8) or b
            }
        }
        val result = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        result.setPixels(out, 0, w, 0, 0, w, h)
        return result
    }
}
