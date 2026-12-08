/*
 * ReviewParts.kt
 * ShowUp · what the Review 01 parts share: the probe's tags, the type scale, the entrance animation and the follow-up
 * inputs (SHOWUP-203)
 *
 * `design_handoff_showup/review/screen-rating-reference.jsx` wins on every number. A value that a token holds comes from the
 * token; every other number is the reference's, and the comment beside it names it.
 */
package com.showup.review

import android.app.TimePickerDialog
import android.text.format.DateFormat
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.SemanticsPropertyKey
import androidx.compose.ui.semantics.SemanticsPropertyReceiver
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.showup.designsystem.Fg
import com.showup.designsystem.FgSubtle
import com.showup.designsystem.Manrope
import com.showup.designsystem.Motion
import com.showup.designsystem.Purple
import com.showup.designsystem.ShowUpEasing
import com.showup.designsystem.cssLineBox
import com.showup.designsystem.rememberMotion
import java.time.LocalTime
import java.util.Locale

/** The parts the pixel probe (Task 7) measures one by one. */
const val REVIEW_HERO_TAG = "review:hero"
const val REVIEW_WHY_TAG = "review:why"
const val REVIEW_SEGMENT_SELF_TAG = "review:segment-self"
const val REVIEW_SEGMENT_PARTNER_TAG = "review:segment-partner"
const val REVIEW_SEGMENT_PLACE_TAG = "review:segment-place"
const val REVIEW_SEGMENT_TIME_TAG = "review:segment-time"
const val REVIEW_PLACE_INPUT_TAG = "review:place-input"
const val REVIEW_TIME_INPUT_TAG = "review:time-input"
const val REVIEW_VIBE_TAG = "review:vibe"
const val REVIEW_CHARMS_TAG = "review:charms"
const val REVIEW_NEXT_TAG = "review:next"
const val REVIEW_ERROR_TAG = "review:error"
const val REVIEW_SEND_TAG = "review:send"
const val REVIEW_HINT_TAG = "review:hint"
const val REVIEW_TABBAR_TAG = "review:tabbar"
/** The sunset badge in the hero and the 80 above the tab bar: the pixel audit (SHOWUP-203, Task 7) measures both. */
const val REVIEW_HERO_BADGE_TAG = "review:hero-badge"
const val REVIEW_SPACER_TAG = "review:spacer"

/** One charm tile and one vibe tile each carry a tag of their own, so the fit test can count them and hold each to 44. */
fun reviewCharmTag(id: String) = "review:charm:$id"
fun reviewVibeTileTag(row: Int) = "review:vibe-tile:$row"

/** One Manrope style of the reference: a size, a weight, an ink and, when the reference sets one, a line-height multiple. */
internal fun manrope(
    size: Float,
    weight: FontWeight,
    color: Color,
    lineHeight: Float? = null,
    letterSpacing: Float = 0f,
): TextStyle = TextStyle(
    fontFamily = Manrope,
    fontWeight = weight,
    fontSize = size.sp,
    color = color,
    // `normal` when the reference sets none: Compose then takes the font's own metrics, which is what `normal` is.
    lineHeight = if (lineHeight != null) (size * lineHeight).sp else TextUnit.Unspecified,
    // A React NUMBER is px (css-fidelity-rules), so `sp` here is the reference's px.
    letterSpacing = letterSpacing.sp,
)

/** The uppercase small label over an answer: 12 / 700 / 0.08 px, `--liq-fg-subtle` (`suFollowLabel`). */
internal val FollowLabelStyle = manrope(12f, FontWeight.Bold, FgSubtle, letterSpacing = 0.08f)

/** True once a block's entrance has played to its end; the tests read it, nothing else does. */
internal val EntranceFinished = SemanticsPropertyKey<Boolean>("ReviewEntranceFinished")
private var SemanticsPropertyReceiver.entranceFinished by EntranceFinished

/** Where an entrance starts: at its end when it already played (a rotation) or when motion is off. */
internal fun entranceStartsAt(played: Boolean, motionOn: Boolean): Float = if (played || !motionOn) 1f else 0f

/**
 * Whether this block's entrance already played when it mounted: false for a block entering the column, true after a
 * rotation. The flag is set when the block is COMMITTED, not when the fade ends, so a rotation mid-fade does not replay
 * it either, and it is saved with the block's state, which is dropped when the block leaves the composition.
 */
@Composable
internal fun rememberEntrancePlayedAtMount(): Boolean {
    var played by rememberSaveable { mutableStateOf(false) }
    val atMount = remember { played }
    SideEffect { played = true }
    return atMount
}

/**
 * `su-mismatch-in`: opacity 0 -> 1 and a rise from -6 to 0, once, on the block entering the column, on the brand curve.
 * The rise is drawn, never laid out, as CSS `transform` is: nothing below the block moves while it plays. Reduced motion
 * is instant. A block that goes and comes back plays again, because a hidden block is removed and mounts anew; but a
 * ROTATION does not replay it (the browser, the reference, replays nothing): the "already played" flag is saved with the
 * block's state, which is dropped when the block leaves the composition. A process kill may replay.
 */
@Composable
internal fun Modifier.mismatchIn(durationMs: Int): Modifier {
    val motion = rememberMotion()
    val playedAtMount = rememberEntrancePlayedAtMount()
    val progress = remember { Animatable(entranceStartsAt(playedAtMount, motion.enabled)) }
    LaunchedEffect(Unit) {
        if (!playedAtMount && motion.enabled) progress.animateTo(1f, tween(durationMs, easing = ShowUpEasing))
    }
    return semantics { entranceFinished = progress.value >= 1f }.graphicsLayer {
        val p = progress.value
        alpha = p
        translationY = -6.dp.toPx() * (1f - p) // the keyframe's translateY(-6px)
    }
}

/** The time picker's value as the server takes it: zero-padded 24 h, whatever the device's clock shows. */
fun formatPickedTime(hour: Int, minute: Int): String = String.format(Locale.ROOT, "%02d:%02d", hour, minute)

/**
 * The follow-up field's chrome, `suFollowInput`: padding 14 16, radius 18, a 2 px `--liq-primary-500` border, white,
 * Manrope 15 / 1.4. CSS counts the border inside the box, so the padding here is the reference's plus the 2.
 */
private val FollowInputShape = RoundedCornerShape(18.dp)
private val FollowInputPadding = PaddingValues(horizontal = 16.dp + 2.dp, vertical = 14.dp + 2.dp)
private val FollowInputStyle = manrope(15f, FontWeight.Normal, Fg, lineHeight = 1.4f)

/** The browser's own placeholder grey (`#757575`): the reference styles none, so this is the default it draws. */
private val PlaceholderGrey = Color(0xFF757575)

private fun Modifier.followInputChrome(): Modifier = this
    .background(Color.White, FollowInputShape)
    .border(2.dp, Purple, FollowInputShape)
    .padding(FollowInputPadding)

/** The label over a follow-up and its field, together so a screen reader reads them as one question. */
@Composable
internal fun FollowUpBlock(label: String, modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    Column(modifier.semantics(mergeDescendants = true) {}) {
        Text(
            label.uppercase(),
            modifier = Modifier.padding(bottom = 8.dp), // `marginBottom: 8`
            style = FollowLabelStyle,
        )
        content()
    }
}

/**
 * `Where did you meet?`'s field: a free-text input, `Enter location name` until typed. THE CHROME IS INSIDE THE
 * `decorationBox`, so the field's own tap-to-focus covers the whole visible box and not only the text line: a tap in the
 * padding or on the border focuses it.
 */
@Composable
internal fun PlaceInput(value: String, onChange: (String) -> Unit, modifier: Modifier = Modifier) {
    BasicTextField(
        value = value,
        onValueChange = onChange,
        singleLine = true,
        textStyle = FollowInputStyle,
        cursorBrush = SolidColor(Purple),
        modifier = modifier.fillMaxWidth(),
        decorationBox = { inner ->
            Box(Modifier.fillMaxWidth().followInputChrome()) {
                Box(Modifier.cssLineBox(FollowInputStyle.lineHeight)) {
                    if (value.isEmpty()) Text(ReviewCopy.PLACE_PLACEHOLDER, style = FollowInputStyle.copy(color = PlaceholderGrey))
                    inner()
                }
            }
        },
    )
}

/** Opens a time picker for [current] (`HH:mm` or empty) and reports the picked `HH:mm`. */
internal typealias TimePicker = (current: String, onPicked: (String) -> Unit) -> Unit

/** The tests' seam: null draws the system's own dialog; a test supplies a lambda and no dialog is built. */
internal val LocalTimePicker = staticCompositionLocalOf<TimePicker?> { null }

@Composable
private fun rememberSystemTimePicker(): TimePicker {
    val context = LocalContext.current
    return remember(context) {
        { current, onPicked ->
            val start = current.split(':').let { p ->
                val h = p.getOrNull(0)?.toIntOrNull()
                val m = p.getOrNull(1)?.toIntOrNull()
                if (h != null && m != null) LocalTime.of(h.coerceIn(0, 23), m.coerceIn(0, 59)) else LocalTime.now()
            }
            TimePickerDialog(
                context,
                { _, h, m -> onPicked(formatPickedTime(h, m)) },
                start.hour,
                start.minute,
                DateFormat.is24HourFormat(context),
            ).show()
        }
    }
}

/**
 * `When did you meet?`'s field: the browser's `type=time` input, here a read-only box showing HH:mm that opens the system's
 * own time picker. MODIFIER ORDER IS THE HIT AREA: clip, then clickable, THEN the chrome and its padding, so the whole
 * visible box opens the picker. [value] is `HH:mm` or empty; what the picker returns is [formatPickedTime].
 */
@Composable
internal fun TimeInput(value: String, onChange: (String) -> Unit, modifier: Modifier = Modifier) {
    val pick = LocalTimePicker.current ?: rememberSystemTimePicker()
    val shown = value.ifEmpty { "--:--" } // the empty `type=time` field's own placeholder
    Box(
        modifier
            .widthIn(min = 140.dp) // `minWidth: 140`
            .semantics { contentDescription = "${ReviewCopy.TIME_FOLLOW_UP} ${if (value.isEmpty()) "none chosen" else value}" }
            .clip(FollowInputShape)
            .clickable(role = Role.Button) { pick(value, onChange) }
            .followInputChrome(),
    ) {
        Text(shown, modifier = Modifier.cssLineBox(FollowInputStyle.lineHeight), style = FollowInputStyle)
    }
}

/** A full-width wrapper for a block the follow-up slot draws, so the entrance and the column agree. */
@Composable
internal fun Entrance(durationMs: Int, modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    Box(modifier.fillMaxWidth().mismatchIn(durationMs)) { content() }
}
