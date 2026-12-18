package com.siz.siz

import android.graphics.Bitmap
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.text.TextPaint
import android.text.TextUtils
import androidx.core.graphics.PathParser
import java.time.LocalDate

/** The app's typefaces. Null falls back to the system's. */
class WidgetFonts(val letters: Typeface?, val hand: Typeface?, val label: Typeface?, val small: Typeface?)

/**
 * Draws a small fridge door: enamel, chrome handle, the note with what you owe
 * and the next chores as die-cut magnets. It is a bitmap because RemoteViews
 * cannot draw, and everything is measured in dp and scaled once.
 */
class FridgePainter(
    private val data: WidgetData?,
    private val fonts: WidgetFonts,
    private val today: LocalDate,
) {
    fun draw(widthDp: Int, heightDp: Int, density: Float): Bitmap {
        val scale = minOf(density, MAX_EDGE / maxOf(widthDp, heightDp))
        val bitmap = Bitmap.createBitmap(
            (widthDp * scale).toInt().coerceAtLeast(1),
            (heightDp * scale).toInt().coerceAtLeast(1),
            Bitmap.Config.ARGB_8888,
        )
        val canvas = Canvas(bitmap)
        canvas.scale(scale, scale)
        paint(canvas, widthDp.toFloat(), heightDp.toFloat())
        return bitmap
    }

    private fun paint(c: Canvas, w: Float, h: Float) {
        door(c, w, h)
        val chores = data?.chores.orEmpty()
        val right = w - 38f
        if (data == null) {
            note(c, RectF(16f, 16f, right, h - 16f), "Open SIZ", "to fill the fridge", 0f)
            return
        }
        val tall = h >= 168f
        if (tall) {
            name(c, data.flat, 18f, 14f, right - 18f)
            val top = 52f
            val noteBottom = if (chores.isEmpty()) h - 18f else top + (h - top) * .40f
            note(c, RectF(16f, top, right, noteBottom), data.headline, data.amount, -1.6f)
            magnets(c, chores, RectF(12f, noteBottom + 8f, right, h - 12f))
        } else {
            val split = if (chores.isEmpty()) right else 14f + (right - 14f) * (if (w < 230f) .52f else .40f)
            note(c, RectF(14f, 14f, split, h - 14f), data.headline, data.amount, -2.2f)
            magnets(c, chores, RectF(split + 6f, 10f, right, h - 10f))
        }
    }

    private fun door(c: Canvas, w: Float, h: Float) {
        val base = data?.base ?: Color.parseColor("#FFB4D196")
        val light = data?.light ?: Color.parseColor("#FFD9EBC3")
        val deep = data?.deep ?: Color.parseColor("#FF7FA361")
        val rect = RectF(0f, 0f, w, h)
        val door = Path().apply { addRoundRect(rect, RADIUS, RADIUS, Path.Direction.CW) }
        c.drawPath(door, fill().apply {
            shader = LinearGradient(0f, 0f, 0f, h, intArrayOf(mix(base, light, .55f), base, mix(base, deep, .22f)), floatArrayOf(0f, .4f, 1f), Shader.TileMode.CLAMP)
        })
        c.drawPath(door, fill().apply {
            shader = LinearGradient(
                0f, 0f, w, 0f,
                intArrayOf(alpha(deep, .6f), alpha(deep, .1f), alpha(light, 0f), alpha(light, .85f), alpha(light, 0f), alpha(deep, 0f), alpha(deep, .5f)),
                floatArrayOf(0f, .03f, .05f, .1f, .22f, .86f, 1f),
                Shader.TileMode.CLAMP,
            )
        })
        val edge = RectF(rect).apply { inset(1.2f, 1.2f) }
        c.drawRoundRect(edge, RADIUS - 1, RADIUS - 1, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2.4f
            shader = LinearGradient(0f, 0f, 0f, h, intArrayOf(0xD9FFFFFF.toInt(), 0x26FFFFFF, alpha(deep, .9f)), floatArrayOf(0f, .25f, 1f), Shader.TileMode.CLAMP)
        })
        handle(c, RectF(w - 27f, h * .24f, w - 13f, h * .78f), deep)
    }

    private fun handle(c: Canvas, r: RectF, deep: Int) {
        val radius = r.width() / 2
        c.drawRoundRect(RectF(r).apply { offset(-3f, 6f) }, radius, radius, fill(alpha(deep, .8f)).apply { maskFilter = blur(4f) })
        for (y in floatArrayOf(r.top + 13f, r.bottom - 13f)) {
            val foot = RectF(r.left - 4f, y - 8f, r.right + 4f, y + 8f)
            c.drawRoundRect(foot, 5f, 5f, fill().apply {
                shader = LinearGradient(0f, foot.top, 0f, foot.bottom, CHROME, CHROME_STOPS, Shader.TileMode.CLAMP)
            })
        }
        c.drawRoundRect(r, radius, radius, fill().apply {
            shader = LinearGradient(
                r.left, 0f, r.right, 0f,
                intArrayOf(0xFF8E99A8.toInt(), 0xFFFFFFFF.toInt(), 0xFFFFFFFF.toInt(), 0xFFAAB5C2.toInt(), 0xFF566172.toInt(), 0xFFDDE4EA.toInt()),
                floatArrayOf(0f, .18f, .36f, .54f, .74f, 1f),
                Shader.TileMode.CLAMP,
            )
        })
    }

    /** The flat's name in alphabet magnets. */
    private fun name(c: Canvas, text: String, x: Float, y: Float, room: Float) {
        val letters = text.trim().uppercase().map { it.toString() }
        if (letters.isEmpty()) return
        val p = text(28f, Color.WHITE, fonts.letters)
        val gap = 3f
        fun width(s: String) = if (s.isBlank()) p.textSize * .35f else p.measureText(s)
        var wide = letters.sumOf { (width(it) + gap).toDouble() }.toFloat()
        if (wide > room) {
            p.textSize *= room / wide
            wide = room
        }
        var at = x
        letters.forEachIndexed { i, s ->
            if (s.isBlank()) {
                at += width(s) + gap
                return@forEachIndexed
            }
            val (face, side) = LETTERS[i % LETTERS.size]
            val half = p.measureText(s) / 2
            c.save()
            c.translate(at + half, y + 24f)
            c.rotate(TILTS[i % TILTS.size])
            p.color = 0x55161A3C
            p.maskFilter = blur(2f)
            c.drawText(s, -half + 1f, 4f, p)
            p.maskFilter = null
            p.color = side
            c.drawText(s, -half, 2f, p)
            p.color = face
            c.drawText(s, -half, 0f, p)
            c.restore()
            at += half * 2 + gap
        }
    }

    private fun note(c: Canvas, r: RectF, headline: String, amount: String, tilt: Float) {
        c.save()
        c.rotate(tilt, r.centerX(), r.centerY())
        c.drawRect(RectF(r).apply { offset(1.5f, 3f) }, fill(0x47161A3C).apply { maskFilter = blur(3f) })
        c.drawRect(r, fill(0xFFF7FAFF.toInt()))
        val rule = fill(0x4D7FA6DE)
        var y = r.top + 26f
        while (y < r.bottom - 3f) {
            c.drawRect(r.left, y, r.right, y + 1f, rule)
            y += 17f
        }
        val room = r.width() - 14f
        val big = text(30f, BIRO, fonts.hand)
        fit(big, amount, room, 12f)
        val head = text(16f, BIRO, fonts.hand)
        fit(head, headline, room, 9.5f)
        val block = head.textSize + big.textSize * 1.05f
        val top = r.top + maxOf(18f, (r.height() - block) / 2 + 4f)
        centre(c, headline, r.centerX(), top + head.textSize * .8f, head, room)
        val line = top + head.textSize * .8f + big.textSize
        centre(c, amount, r.centerX(), line, big, room)
        val half = minOf(big.measureText(amount), room) / 2
        c.drawPath(
            Path().apply {
                moveTo(r.centerX() - half, line + 5f)
                quadTo(r.centerX(), line + 2.5f, r.centerX() + half, line + 4f)
            },
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 1.5f
                strokeCap = Paint.Cap.ROUND
                color = BIRO
            },
        )
        // A plain red magnet at the top.
        val cx = r.centerX()
        val cy = r.top + 3f
        c.drawCircle(cx + 1f, cy + 3.5f, 8f, fill(0x59161A3C).apply { maskFilter = blur(2f) })
        c.drawCircle(cx, cy + 1.6f, 8f, fill(0xFF8F2012.toInt()))
        c.drawCircle(cx, cy, 8f, fill(0xFFDD3F28.toInt()))
        c.drawCircle(cx - 2.4f, cy - 2.8f, 2f, fill(0x99FFFFFF.toInt()))
        c.restore()
    }

    private fun magnets(c: Canvas, chores: List<WidgetChore>, area: RectF) {
        if (chores.isEmpty()) return
        val fits = (area.width() / 62f).toInt().coerceIn(1, 3)
        val shown = chores.take(fits)
        val cell = area.width() / shown.size
        val label = 33f
        val art = minOf(cell - 14f, area.height() - label - 8f, 74f).coerceAtLeast(20f)
        val top = area.top + maxOf(4f, (area.height() - art - label) / 2)
        shown.forEachIndexed { i, chore ->
            val cx = area.left + cell * (i + .5f)
            c.save()
            c.rotate(TILTS[(i + 1) % TILTS.size] * .7f, cx, top + art / 2)
            magnet(c, chore.art, cx - art / 2, top, art)
            strip(c, chore, cx, top + art + 3f, minOf(cell - 4f, 104f))
            c.restore()
        }
    }

    /** Die-cut: the drawing grown outwards in white, with a rubber edge. */
    private fun magnet(c: Canvas, art: List<Layer>, x: Float, y: Float, size: Float) {
        val paths = art.mapNotNull { l -> PathParser.createPathFromPathData(l.path)?.let { it to l } }
        c.save()
        c.translate(x, y)
        c.scale(size / GRID, size / GRID)
        fun cut(dy: Float, color: Int, soft: Float = 0f) {
            c.save()
            c.translate(0f, dy)
            val f = fill(color)
            val s = stroke(color, LINE + 9f)
            if (soft > 0f) {
                f.maskFilter = blur(soft)
                s.maskFilter = blur(soft)
            }
            for ((p, l) in paths) {
                if (l.fill != null) c.drawPath(p, f)
                if (l.line || l.fill == null) c.drawPath(p, s)
            }
            c.restore()
        }
        cut(6f, 0x40161A3C, 4f)
        cut(3.4f, 0xFF9BA3B7.toInt())
        cut(0f, Color.WHITE)
        val ink = stroke(INK, LINE)
        for ((p, l) in paths) {
            l.fill?.let { c.drawPath(p, fill(it)) }
            if (l.line) c.drawPath(p, ink)
        }
        c.restore()
    }

    private fun strip(c: Canvas, chore: WidgetChore, cx: Float, y: Float, room: Float) {
        val words = dueWords(chore.due, today)
        val late = chore.due.isBefore(today)
        val title = text(12.5f, INK, fonts.label)
        val sub = text(11f, if (late) OWE_RED else INK_SOFT, if (late) fonts.label else fonts.small)
        var line = "${chore.who}, $words"
        fit(title, chore.name, room - 5f, 9f)
        fit(sub, line, room - 5f, 9f)
        // Not enough paper for how late, so just say that it is.
        if (late && sub.measureText(line) > room - 5f) line = "${chore.who}, late"
        val w = minOf(room, maxOf(title.measureText(chore.name), sub.measureText(line)) + 12f)
        val r = RectF(cx - w / 2, y, cx + w / 2, y + 31f)
        c.drawRoundRect(RectF(r).apply { offset(0f, 1.6f) }, 4f, 4f, fill(0xFF9BA3B7.toInt()))
        c.drawRoundRect(r, 4f, 4f, fill(Color.WHITE))
        centre(c, chore.name, cx, y + 13f, title, w - 4f)
        centre(c, line, cx, y + 26f, sub, w - 4f)
    }

    private fun centre(c: Canvas, s: String, cx: Float, y: Float, p: TextPaint, room: Float) {
        val fitted = TextUtils.ellipsize(s, p, room, TextUtils.TruncateAt.END).toString()
        c.drawText(fitted, cx - p.measureText(fitted) / 2, y, p)
    }

    private fun fit(p: TextPaint, s: String, room: Float, smallest: Float) {
        val wide = p.measureText(s)
        if (wide > room) p.textSize = maxOf(smallest, p.textSize * room / wide)
    }

    private fun text(size: Float, color: Int, face: Typeface?) = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
        textSize = size
        this.color = color
        typeface = face ?: Typeface.DEFAULT_BOLD
    }

    private fun fill(color: Int = Color.BLACK) = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }

    private fun stroke(color: Int, width: Float) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        this.color = color
        style = Paint.Style.STROKE
        strokeWidth = width
        strokeJoin = Paint.Join.ROUND
        strokeCap = Paint.Cap.ROUND
    }

    private fun blur(r: Float) = BlurMaskFilter(r, BlurMaskFilter.Blur.NORMAL)

    private fun alpha(color: Int, a: Float) = Color.argb((a * 255).toInt(), Color.red(color), Color.green(color), Color.blue(color))

    private fun mix(a: Int, b: Int, t: Float) = Color.rgb(
        (Color.red(a) + (Color.red(b) - Color.red(a)) * t).toInt(),
        (Color.green(a) + (Color.green(b) - Color.green(a)) * t).toInt(),
        (Color.blue(a) + (Color.blue(b) - Color.blue(a)) * t).toInt(),
    )

    companion object {
        private const val RADIUS = 24f
        private const val GRID = 64f
        private const val LINE = 2.6f

        /** RemoteViews refuses very large bitmaps. */
        private const val MAX_EDGE = 1000f

        private val INK = 0xFF1F2766.toInt()
        private val INK_SOFT = 0xFF555C86.toInt()
        private val BIRO = 0xFF2B3AAE.toInt()
        private val OWE_RED = 0xFFB23018.toInt()
        private val CHROME = intArrayOf(
            0xFFDCE3EA.toInt(), 0xFFFFFFFF.toInt(), 0xFFB9C4D0.toInt(), 0xFF5C6879.toInt(), 0xFFA9B4C2.toInt(), 0xFFF3F6F9.toInt(), 0xFF98A3B2.toInt(),
        )
        private val CHROME_STOPS = floatArrayOf(0f, .18f, .4f, .52f, .62f, .84f, 1f)
        private val LETTERS = listOf(
            0xFFDD3F28.toInt() to 0xFF8F2012.toInt(),
            0xFF2C5FD3.toInt() to 0xFF173A8C.toInt(),
            0xFFF7B719.toInt() to 0xFFB07C05.toInt(),
            0xFF168355.toInt() to 0xFF0A5234.toInt(),
        )
        private val TILTS = floatArrayOf(-5f, 4f, -2f, 6f, -4f, 3f)
    }
}
