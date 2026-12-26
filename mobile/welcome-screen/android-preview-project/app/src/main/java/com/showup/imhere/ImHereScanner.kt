/*
 * ImHereScanner.kt
 * ShowUp · O and P, the scanner (SHOWUP-211, Date 03), from `ImHereScanner` in `screen-imhere-reference.jsx`
 *
 * FULL SCREEN over the Date screen (or the chat), never a sheet. The reference's dark ground, its ✕ and title, the
 * 250 viewfinder with its four corners and the orange line, and under it the hint (O) or the red box and `Try again`
 * (P). The camera is the platform's (CameraX), the frame and the copy are ours ("What is not ours").
 *
 * THE CAMERA IS IN THE VIEWFINDER. The reference has no camera: its ground is a stand-in for one, and the viewfinder's
 * own fill is `rgba(255,255,255,.04)`. The live picture is drawn where that fill is, clipped to the frame's 24 radius;
 * the ground, the copy and the buttons stay exactly as drawn, so the white copy is read on the dark plum it was
 * designed on, not on whatever the camera sees. The analyser reads the WHOLE camera frame, so a code anywhere in view
 * is read -- the viewfinder is where to aim, not a crop.
 *
 * THE PERMISSION IS ASKED WHEN THE SCANNER OPENS (R13). Denied: the error frame, P's wording, with `Try again` (which
 * asks again, or opens the app's Settings once refused for good) and the ✕ to leave. A code is read only while the
 * view model takes one (`ImHereUi.scanning`), through a new [QrScanSession] each time the scanner opens.
 *
 * MOTION (R16): the scan line sweeps the viewfinder ([Motion.SCAN_SWEEP]); with reduced motion it stays where the
 * reference draws it, across the middle. P draws no line.
 *
 * THE VIEWFINDER IS THE FLEXIBLE ELEMENT (fix round 1, I1). The reference's 250 frame, P's box and `Try again` do not
 * fit a 320 x 686 or 375 x 667 phone at the largest type: the type is never shrunk, so the artwork is -- the frame
 * gives way from 250 down to [FRAME_MIN] ([ScannerMiddle]). Only past that does the middle scroll, so `Try again` is
 * always reachable. At the default type every phone draws the reference's 250.
 *
 * THE SYSTEM BARS' ICONS ARE LIGHT while the scanner is up (fix round 1, M3): edge-to-edge's automatic style draws them
 * dark on a light screen, which is nearly invisible on the scanner's plum. Restored as they were when it closes.
 */
package com.showup.imhere

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.SystemClock
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.view.CameraController
import androidx.camera.view.LifecycleCameraController
import androidx.camera.view.PreviewView
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.showup.date.pressable
import com.showup.designsystem.Danger
import com.showup.designsystem.Lora
import com.showup.designsystem.Manrope
import com.showup.designsystem.Motion
import com.showup.designsystem.CssEase
import com.showup.designsystem.Orange
import com.showup.designsystem.ScannerGlow
import com.showup.designsystem.ScannerGround
import com.showup.designsystem.SheetPrimaryButton
import com.showup.designsystem.boxShadow
import com.showup.designsystem.blinkLineBox
import com.showup.designsystem.prettyWrap
import com.showup.designsystem.rememberMotion
import com.showup.welcome.BrandIcon
import com.showup.welcome.Icon
import java.util.concurrent.Executors

const val IM_HERE_SCANNER_TAG = "imhere:scanner"
const val IM_HERE_SCANNER_CLOSE_TAG = "imhere:scanner-close"
const val IM_HERE_VIEWFINDER_TAG = "imhere:viewfinder"
const val IM_HERE_SCAN_LINE_TAG = "imhere:scan-line"
const val IM_HERE_SCAN_ERROR_TAG = "imhere:scan-error"
const val IM_HERE_SCAN_RETRY_TAG = "imhere:scan-retry"

/** The title: Lora 700 21 / 1.2, white. */
private val ScannerTitle = TextStyle(color = Color.White, fontFamily = Lora, fontWeight = FontWeight.Bold, fontSize = 21.sp, lineHeight = (21 * 1.2).sp)

/** The ✕'s spoken name, the reference's `aria-label="Close"`: not on screen, so not in [ImHereCopy]. */
private const val CLOSE_LABEL = "Close"

/** The viewfinder's side and corner radius, the corners' arm and stroke, the line's inset: the reference's. */
private val FRAME = 250.dp

/**
 * The smallest the viewfinder gives way to before the middle scrolls instead: still a frame to aim a phone at, with
 * room for its 34 corners and the sweep. Not the reference's: it draws one size, and this is the fit's answer.
 */
private val FRAME_MIN = 160.dp
private val FRAME_RADIUS = 24.dp
private val CORNER = 34.dp
private val CORNER_RADIUS = 22.dp
private val CORNER_STROKE = 4.dp
private val LINE_INSET = 22.dp

/**
 * O ([error] false) and P ([error] true). [preview] is the camera's picture for the viewfinder; null draws the
 * reference's empty frame (no permission yet, previews, tests).
 *
 * Top: the safe area, then a row (pad 0 14, gap 10, centred): the ✕ (44, round, white 14 %, `x` 20 / 2.4) and
 * `Scan {name}'s code` (Lora 700 21 / 1.2, white). Middle (flex 1, centred, gap 22, pad 0 28): the viewfinder 250
 * (radius 24, white 4 %; four 34 corners, 4 white, outer radius 22; the line inset 22, 2 tall, `--liq-orange-500` with
 * a 12 glow), then the hint (15 / 1.5 white, centred, pretty) -- or P's box (pad 12 14, radius 14, red 18 % under a 1
 * px red 45 % border, `alert-circle` 17 / 2.2 white 1 down, gap 9, 14 / 600 / 1.4 white, pretty) over `Try again`,
 * gap 12. Bottom: 40, or the gesture bar if it is taller.
 */
@Composable
fun ImHereScanner(
    name: String,
    error: Boolean,
    onCancel: () -> Unit,
    onRetry: () -> Unit,
    modifier: Modifier = Modifier,
    preview: (@Composable () -> Unit)? = null,
) {
    BackHandler(onBack = onCancel)
    LightSystemBarIcons()
    Box(
        modifier
            .fillMaxSize()
            .testTag(IM_HERE_SCANNER_TAG)
            .scannerGround()
            // Nothing under the scanner answers a touch: it is full screen. The host hides what is under it from TalkBack.
            .pointerInput(Unit) { awaitPointerEventScope { while (true) awaitPointerEvent().changes.forEach { it.consume() } } },
    ) {
        Column(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.statusBars)) {
            Row(
                Modifier.fillMaxWidth().padding(horizontal = 14.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    Modifier
                        .size(44.dp)
                        .testTag(IM_HERE_SCANNER_CLOSE_TAG)
                        .pressable(Role.Button, onClick = onCancel)
                        .semantics { contentDescription = CLOSE_LABEL }
                        .background(Color.White.copy(alpha = 0.14f), CircleShape),
                    contentAlignment = Alignment.Center,
                ) { Icon(BrandIcon.Close, 20.dp, tint = Color.White, strokeWidth = 2.4f) }
                Text(
                    ImHereCopy.named(ImHereCopy.SCAN_CODE, name),
                    Modifier.weight(1f).semantics { heading() }.blinkLineBox(ScannerTitle),
                    style = ScannerTitle,
                )
            }
            // The middle: flex 1, pad 0 28, its two blocks centred, gap 22 -- scrolling only once the frame is at its least.
            BoxWithConstraints(Modifier.weight(1f).fillMaxWidth()) {
                val room = maxHeight
                Box(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                    ScannerMiddle(
                        room = room,
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 28.dp),
                        viewfinder = { Viewfinder(line = !error, preview = preview) },
                    ) {
                        if (error) {
                            Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                ScanError(ImHereCopy.named(ImHereCopy.SCAN_ERROR, name))
                                SheetPrimaryButton(ImHereCopy.TRY_AGAIN, onRetry, Modifier.testTag(IM_HERE_SCAN_RETRY_TAG))
                            }
                        } else {
                            val hint = AnnotatedString(ImHereCopy.named(ImHereCopy.SCANNER_HINT, name))
                            val style = TextStyle(fontFamily = Manrope, fontSize = 15.sp, lineHeight = (15 * 1.5).sp, color = Color.White, textAlign = TextAlign.Center)
                            Text(hint, Modifier.prettyWrap(hint, style, centered = true).blinkLineBox(style), style = style)
                        }
                    }
                }
            }
            // The reference's 40 under the content: the home indicator's room. A taller gesture or button bar wins.
            val bottom = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
            Spacer(Modifier.height(maxOf(bottom, 40.dp)))
        }
    }
}

/** `radial-gradient(120% 80% at 50% 40%, #3b3346 0%, #1a1420 70%)`: an ellipse, so a circle drawn squashed. */
private fun Modifier.scannerGround(): Modifier = drawBehind {
    val rx = size.width * 1.2f
    val ry = size.height * 0.8f
    val centre = Offset(size.width * 0.5f, size.height * 0.4f)
    val squash = ry / rx
    drawRect(ScannerGround)
    scale(scaleX = 1f, scaleY = squash, pivot = centre) {
        // In the squashed space the screen's rows are 1 / squash apart: cover them all.
        drawRect(
            Brush.radialGradient(0f to ScannerGlow, 0.7f to ScannerGround, 1f to ScannerGround, center = centre, radius = rx),
            topLeft = Offset(0f, centre.y - centre.y / squash),
            size = Size(size.width, size.height / squash),
        )
    }
}

/**
 * The viewfinder over what sits under it, centred in [room] with 22 between them. The block under it (O's hint, or P's
 * box and `Try again`) is measured first and never squeezed; the frame takes what is left, from [FRAME] down to
 * [FRAME_MIN]. Taller than [room] even then, the column grows past it and the scroll around it takes over.
 */
@Composable
private fun ScannerMiddle(
    room: Dp,
    modifier: Modifier,
    viewfinder: @Composable () -> Unit,
    below: @Composable () -> Unit,
) {
    Layout(contents = listOf(viewfinder, below), modifier = modifier) { (frames, belows), constraints ->
        val width = constraints.maxWidth
        val gap = 22.dp.roundToPx()
        val under = belows.first().measure(Constraints(maxWidth = width))
        val side = scannerFrameSide(room.roundToPx(), under.height, gap, FRAME_MIN.roundToPx(), FRAME.roundToPx())
            .coerceAtMost(width)
        val frame = frames.first().measure(Constraints.fixed(side, side))
        val total = side + gap + under.height
        val height = maxOf(room.roundToPx(), total)
        layout(width, height) {
            val top = (height - total) / 2
            frame.place((width - side) / 2, top)
            under.place((width - under.width) / 2, top + side + gap)
        }
    }
}

/** The frame's side: what [room] leaves after the block [below] and the [gap], between [least] and [most]. */
internal fun scannerFrameSide(room: Int, below: Int, gap: Int, least: Int, most: Int): Int =
    (room - gap - below).coerceIn(least, most)

/** The frame, at the side its parent gives it: the camera (or the reference's 4 % fill) clipped to 24, the corners, O's line. */
@Composable
private fun Viewfinder(line: Boolean, preview: (@Composable () -> Unit)?) {
    BoxWithConstraints(Modifier.fillMaxSize().testTag(IM_HERE_VIEWFINDER_TAG).clearAndSetSemantics {}) {
        val side = maxWidth
        Box(
            Modifier
                .fillMaxSize()
                .clip(RoundedCornerShape(FRAME_RADIUS))
                .background(Color.White.copy(alpha = 0.04f)),
        ) { preview?.invoke() }
        Corners()
        if (line) ScanLine(side)
    }
}

/**
 * Light status- and navigation-bar icons while the scanner is composed, the window's own style back after. Nothing
 * outside an Activity (a preview) has bars to change.
 */
@Composable
private fun LightSystemBarIcons() {
    val view = LocalView.current
    DisposableEffect(view) {
        var context = view.context
        while (context is android.content.ContextWrapper && context !is android.app.Activity) context = context.baseContext
        val window = (context as? android.app.Activity)?.window ?: return@DisposableEffect onDispose {}
        val bars = WindowCompat.getInsetsController(window, view)
        val status = bars.isAppearanceLightStatusBars
        val navigation = bars.isAppearanceLightNavigationBars
        bars.isAppearanceLightStatusBars = false
        bars.isAppearanceLightNavigationBars = false
        onDispose {
            bars.isAppearanceLightStatusBars = status
            bars.isAppearanceLightNavigationBars = navigation
        }
    }
}

/**
 * The corners: each a 34 box with two 4 white borders meeting in a 22 outer radius. Drawn as one stroke per corner
 * along the border's middle (2 in from the edge, radius 20), square-ended at the arm's 34, as CSS ends a border.
 */
@Composable
private fun Corners() = Canvas(Modifier.fillMaxSize()) {
    val w = CORNER_STROKE.toPx()
    val half = w / 2f
    val arm = CORNER.toPx()
    val r = CORNER_RADIUS.toPx() - half
    val path = Path().apply {
        moveTo(half, arm)
        lineTo(half, half + r)
        arcTo(Rect(half, half, half + 2 * r, half + 2 * r), 180f, 90f, false)
        lineTo(arm, half)
    }
    val stroke = Stroke(width = w, cap = StrokeCap.Butt)
    val turns = listOf(0f, 90f, 180f, 270f)
    for (turn in turns) {
        rotate(turn, pivot = center) { drawPath(path, Color.White, style = stroke) }
    }
}

/** O's line: 2 tall, inset 22 each side, orange with a 12 glow; sweeping the frame, or still across its middle. */
@Composable
private fun LineAt(offsetPx: () -> Float) {
    Box(
        Modifier
            .fillMaxWidth()
            .padding(horizontal = LINE_INSET)
            .height(2.dp)
            .graphicsLayer { translationY = offsetPx() }
            .testTag(IM_HERE_SCAN_LINE_TAG)
            .boxShadow(fill = Orange, cornerRadius = 0.dp, shadow = Orange, offsetY = 0.dp, blur = 12.dp),
    )
}

@Composable
private fun ScanLine(side: Dp) {
    val motion = rememberMotion()
    val frame = with(LocalDensity.current) { side.toPx() }
    val inset = with(LocalDensity.current) { LINE_INSET.toPx() }
    val thick = with(LocalDensity.current) { 2.dp.toPx() }
    // `top: 50%`: the line's top edge on the frame's middle.
    val middle = frame / 2f
    if (motion.enabled) {
        val transition = rememberInfiniteTransition(label = "imhere-scan")
        val at by transition.animateFloat(
            initialValue = inset,
            targetValue = frame - inset - thick,
            animationSpec = infiniteRepeatable(tween(Motion.SCAN_SWEEP, easing = CssEase), RepeatMode.Reverse),
            label = "imhere-scan-line",
        )
        LineAt { at }
    } else {
        LineAt { middle }
    }
}

/** P's red box, announced as it appears (`role="alert"`). */
@Composable
private fun ScanError(text: String) {
    val shape = RoundedCornerShape(14.dp)
    Row(
        Modifier
            .fillMaxWidth()
            .testTag(IM_HERE_SCAN_ERROR_TAG)
            .semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Assertive }
            .background(Danger.copy(alpha = 0.18f), shape)
            .border(1.dp, Danger.copy(alpha = 0.45f), shape)
            // 12 14, plus the 1 px border CSS counts in the box.
            .padding(horizontal = 15.dp, vertical = 13.dp),
        horizontalArrangement = Arrangement.spacedBy(9.dp),
        verticalAlignment = Alignment.Top,
    ) {
        Box(Modifier.padding(top = 1.dp)) { Icon(BrandIcon.AlertCircle, 17.dp, tint = Color.White, strokeWidth = 2.2f) }
        val t = AnnotatedString(text)
        val style = TextStyle(fontFamily = Manrope, fontWeight = FontWeight.SemiBold, fontSize = 14.sp, lineHeight = (14 * 1.4).sp, color = Color.White)
        Text(t, Modifier.weight(1f).prettyWrap(t, style).blinkLineBox(style), style = style)
    }
}

// ── the camera ──────────────────────────────────────────────────────────────────────────────────

/**
 * The scanner with the camera: the permission asked as it opens, the back camera's picture in the viewfinder and its
 * frames to a [QrScanSession] made for this opening. [failed] is P (a code the server refused); [scanning] is the
 * view model's `ui.scanning`, read on the camera's thread; [onCode] is `scan(token)`, called on the main thread.
 */
@Composable
fun ImHereCameraScanner(
    name: String,
    failed: Boolean,
    scanning: () -> Boolean,
    onCode: (String) -> Unit,
    onCancel: () -> Unit,
    onRetry: () -> Unit,
) {
    val context = LocalContext.current
    fun held() = ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
    var granted by remember { mutableStateOf(held()) }
    var denied by remember { mutableStateOf(false) }
    // Refused and the system will not ask again (it answers a new request at once, with no dialog): only the app's
    // Settings page can grant it now, as iOS sends a second refusal there. This was a dead `Try again`. Read right
    // after an ask, so the rationale flag's other false -- never asked -- cannot be the one seen here.
    var forGood by remember { mutableStateOf(false) }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { ok ->
        granted = ok
        denied = !ok
        forGood = !ok && (context as? Activity)?.let {
            !ActivityCompat.shouldShowRequestPermissionRationale(it, Manifest.permission.CAMERA)
        } == true
    }
    LaunchedEffect(Unit) { if (!granted) ask.launch(Manifest.permission.CAMERA) }
    // Granted in Settings while away: the camera opens on the way back.
    val owner = LocalLifecycleOwner.current
    DisposableEffect(owner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME && held()) {
                granted = true
                denied = false
            }
        }
        owner.lifecycle.addObserver(observer)
        onDispose { owner.lifecycle.removeObserver(observer) }
    }
    ImHereScanner(
        name = name,
        error = failed || denied,
        onCancel = onCancel,
        // Denied: Try again asks again, or opens Settings once refused for good; ON_RESUME above opens the camera.
        onRetry = {
            when {
                granted -> onRetry()
                forGood -> runCatching { context.startActivity(appSettingsIntent(context.packageName).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
                else -> ask.launch(Manifest.permission.CAMERA)
            }
        },
        preview = if (granted) ({ QrCameraPreview(scanning, onCode) }) else null,
    )
}

/**
 * The back camera (or whichever exists: an emulator may have only a front one), analysis only, keep-only-latest, bound
 * to the screen's lifecycle while the scanner is up and unbound with it, so the camera is never open behind the Date
 * screen. Each image's Y plane goes to a session made here, one per opening.
 */
@Composable
private fun QrCameraPreview(scanning: () -> Boolean, onCode: (String) -> Unit) {
    val context = LocalContext.current
    val owner = LocalLifecycleOwner.current
    val accepting by rememberUpdatedState(scanning)
    val deliver by rememberUpdatedState(onCode)
    val controller = remember(context) { LifecycleCameraController(context) }
    DisposableEffect(owner, controller) {
        val main = ContextCompat.getMainExecutor(context)
        val worker = Executors.newSingleThreadExecutor()
        val session = QrScanSession(
            now = SystemClock::elapsedRealtime,
            accepting = { accepting() },
            deliver = { token -> main.execute { deliver(token) } },
        )
        controller.setEnabledUseCases(CameraController.IMAGE_ANALYSIS)
        controller.imageAnalysisBackpressureStrategy = ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST
        // The back camera; a phone (an emulator) with only a front one switches to it once the controller knows what
        // the phone has -- `hasCamera` throws until then, so asking at once always answered "back".
        controller.cameraSelector = CameraSelector.DEFAULT_BACK_CAMERA
        var open = true
        controller.initializationFuture.addListener({
            val frontOnly = runCatching {
                !controller.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA) && controller.hasCamera(CameraSelector.DEFAULT_FRONT_CAMERA)
            }.getOrDefault(false)
            if (open && frontOnly) controller.cameraSelector = CameraSelector.DEFAULT_FRONT_CAMERA
        }, main)
        controller.setImageAnalysisAnalyzer(worker, QrAnalyzer(session))
        controller.bindToLifecycle(owner)
        onDispose {
            open = false
            controller.clearImageAnalysisAnalyzer()
            controller.unbind()
            worker.shutdown()
        }
    }
    AndroidView(
        factory = { ctx ->
            PreviewView(ctx).apply {
                scaleType = PreviewView.ScaleType.FILL_CENTER
                this.controller = controller
            }
        },
        modifier = Modifier.fillMaxSize(),
    )
}
