/*
 * EvidenceScreenshots.kt
 * ShowUp · the images each ticket's last acceptance criterion asks for
 *
 * SHOWUP-155, SHOWUP-156 and SHOWUP-158 all end the same way: "Evidence of done: attach
 * screenshots of all <n> states at 375 x 667, 390 x 844 and 430 x 932". Three, twenty-one and
 * twenty-four images.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * WHY THIS IS A TEST AND NOT A PERSON WITH AN EMULATOR
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * Forty-eight screenshots taken by hand is an afternoon, and it is an afternoon again the next
 * time a colour changes. Worse, it is an afternoon of screenshots nobody can check: a person
 * resizing an emulator three times and walking seven states is a person who will, at some point,
 * capture the same state twice and not notice.
 *
 * The fit harness already renders every state at every size; this asks it for the pixels instead
 * of the measurements. The states are the SAME LIST the fit sweeps use, deliberately -- if a state
 * is added to one and not the other, the counts below stop matching the tickets and this fails.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * WHAT THESE IMAGES ARE, AND WHAT THEY ARE NOT
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * They are the composition, rendered into the device's SAFE AREA at that device's size, with the
 * platform's own fonts. That is what the acceptance criteria are about: all content visible,
 * nothing clipped, the CTA on screen.
 *
 * They are NOT a device screenshot. There is no status bar, no gesture bar, no keyboard and no
 * wallpaper behind a translucent system bar, because none of those is ours. The tickets' own
 * reference files draw a mocked status bar for the same reason and say not to build it.
 *
 * Written to `app/build/evidence/`, which is not committed -- an image is a build output, and
 * forty-eight of them in git is a repository nobody can clone on a train.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * WHY THIS CLASS RUNS IN ITS OWN GRADLE INVOCATION
 * ─────────────────────────────────────────────────────────────────────────────
 *
 *     ./gradlew :app:testDebugUnitTest -Pevidence
 *
 * The ordinary run excludes it (`app/build.gradle.kts`), and CI runs it as a second step. A Compose
 * test that shares a JVM with it, after it, can never go idle: on PR #143 (21 Oct 2026) all three
 * MediaAboveTheFoldTest cases failed with "Compose did not get idle after 10074146 attempts in 60
 * SECONDS", because a new test class had moved `forkEvery(4)`'s grouping so that one followed this.
 *
 * Reproduced locally with this class rendering the Check-In gate and nothing else, then ANY
 * `runComposeUiTest` -- a static Canvas included. What it takes: the raw `ComposeView` render here
 * AND animations off. Restoring the scale, disposing the composition and detaching the view each
 * left it failing, so the exact hold on Compose's test machinery is below our code. Three fixes
 * that each did not hold are the sign to stop sharing the JVM rather than try a fourth.
 *
 * The 14 Oct fix below (destroying each Activity) was the same class of failure seen once
 * before: HarnessSelfTest grouped after this one.
 */
package com.showup.fit

import com.showup.designsystem.ShowUpRecord

import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Looper
import android.provider.Settings
import android.view.Choreographer
import android.view.View
import androidx.activity.ComponentActivity
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import kotlin.math.roundToInt
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.node.RootForTest
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.platform.AndroidUiFrameClock
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.createLifecycleAwareWindowRecomposer
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Dispatchers
import org.robolectric.Robolectric
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import java.util.concurrent.TimeUnit
import com.showup.profile.CameraAccess
import com.showup.profile.FUTURE_B
import com.showup.profile.INTERESTS_B
import com.showup.profile.INTERESTS_C
import com.showup.profile.INTERESTS_D
import com.showup.profile.LIFE_B
import com.showup.profile.ProfileInterestsScreen
import com.showup.profile.ProfileLifeAheadScreen
import com.showup.profile.ProfileLifeNowScreen
import com.showup.profile.LocationState
import com.showup.profile.ProfileLocationScreen
import com.showup.profile.LibraryAccess
import com.showup.profile.PhotoGridState
import com.showup.profile.PickedPhoto
import com.showup.profile.ProfileEmbraceScreen
import com.showup.profile.MediaAccess
import com.showup.profile.MediaArtefact
import com.showup.profile.MediaPermission
import com.showup.profile.MediaCaptureScreen
import com.showup.profile.MediaEntryPoint
import com.showup.profile.MediaKind
import com.showup.profile.MediaPlayback
import com.showup.profile.PlaybackSource
import com.showup.profile.MediaSheet
import com.showup.profile.MediaState
import com.showup.profile.MediaTake
import com.showup.profile.MediaUploadStatus
import com.showup.profile.ProfileMediaScreen
import com.showup.profile.DeactivationPrompt
import com.showup.profile.InterestChannel
import com.showup.profile.ProfileNotificationsScreen
import androidx.compose.foundation.ScrollState
import com.showup.profile.ProfileReachabilityScreen
import com.showup.profile.ReachabilityState
import com.showup.profile.ProfilePhotosScreen
import com.showup.profile.RecordingPhase
import com.showup.profile.ProfilePromptsScreen
import com.showup.profile.PROMPT_SAMPLE_AT_CAP
import com.showup.profile.PROMPT_SAMPLE_MID
import com.showup.profile.PromptSheet
import com.showup.profile.PromptsState
import com.showup.profile.SavedPrompt
import com.showup.profile.UploadStatus
import com.showup.checkin.CheckInAvailabilityScreen
import com.showup.checkin.CheckInCopy
import com.showup.checkin.CheckInFilters
import com.showup.checkin.CheckInFiltersScreen
import com.showup.checkin.CheckInGateScreen
import com.showup.checkin.CheckInIntroScreen
import com.showup.checkin.CheckInMotivationScreen
import com.showup.checkin.CheckInStep
import com.showup.checkin.CheckInUpliftScreen
import com.showup.checkin.CheckInVibeScreen
import com.showup.checkin.SlotTier
import com.showup.checkin.checkInDays
import com.showup.checkin.gridOf
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w600dp-h1200dp-xhdpi")
class EvidenceScreenshots {

    /**
     * The three frames every ticket names, by name rather than by number.
     *
     * Pulled from [DEVICES] so the safe-area insets are the same ones the fit sweeps measure
     * against -- a screenshot taken at a different usable height than the one that was measured is
     * evidence for a screen nobody tested.
     */
    private val frames = DEVICES.filter { it.inAcceptanceCriteria }

    private val out = File("build/evidence").apply { mkdirs() }

    /**
     * Every file this RUN wrote, so the counts below measure the run rather than the directory.
     *
     * They used to count what was on disk, and the directory is never cleared -- so a state renamed
     * between runs left its old file behind and the count failed with a number nobody could place.
     * That happened the first time the two playing states were added, and the failure said the
     * ticket wanted 30 images and found 36 when the run had produced exactly 30.
     */
    private val written = mutableListOf<String>()

    /**
     * How much virtual time each render is given.
     *
     * Two frames at 60Hz is 33ms; 200 is generous enough that a slow composition is never cut
     * short and small enough that thirty renders cost no real time at all. See [settle].
     */
    private val SETTLE_MS = 200L

    /** Layout-and-settle passes after the first, before the shutter. */
    private val SETTLE_PASSES = 3

    /**
     * Renders one state at each frame and writes the pixels.
     *
     * WHY THE VIEW IS DRAWN INTO A BITMAP RATHER THAN `captureToImage()`.
     *
     * The obvious call is the test API's own: `onNodeWithTag(...).captureToImage()`. Under
     * Robolectric it times out -- "Condition still not satisfied after 2000 ms" -- because that
     * path asks the WINDOW to redraw and wait for the frame, and Robolectric has no surface to
     * produce one from. It is built for an instrumented device.
     *
     * A `ComposeView` measured, laid out and drawn into a `Bitmap` needs no window at all, which
     * is the same thing every Robolectric screenshot library does underneath. `GraphicsMode.NATIVE`
     * is what makes the result real pixels rather than a no-op canvas -- the same annotation the
     * fit harness needs for font metrics, and for the same reason.
     */
    @OptIn(ExperimentalComposeUiApi::class)
    private fun shoot(
        ticket: String,
        state: String,
        /**
         * The system font size to render at, as a multiplier.
         *
         * 1.0 for the ticket frames, which are what the design was drawn at. The tight sweep below
         * uses 2.0, because that and the narrowest phone together are where every layout bug in
         * this flow has actually been found.
         */
        fontScale: Float = 1f,
        /** Which frames to render. Defaults to the three the tickets name. */
        devices: List<Device> = frames,
        /**
         * Drives this state to the end of its scroll before the shutter opens.
         *
         * A RAW `ComposeView`, not a test rule: there is no `performScrollTo` here and no gesture
         * to send. So the screen's scroll position is hoisted, handed in by the caller, and then
         * pushed past any plausible content height -- Compose clamps it to `maxValue`, which is
         * exactly "scrolled to the bottom" and needs no arithmetic about how tall the content is.
         *
         * AFTER LAYOUT, necessarily: `maxValue` does not exist until the content is measured.
         */
        scrolled: ScrollState? = null,
        // A card in the middle of the page needs its own anchor. Jumping to the end hides it above the viewport.
        scrollToTag: String? = null,
        /** The scroll the shutter opens at: 100 000 is the end; a negative value is the top (SHOWUP-214's sheet, whose shell is held at its end here). */
        scrollDelta: Float = 100_000f,
        /**
         * Cuts the image to the content's own height: for a full-length capture, whose frame is
         * only an upper bound. A fixed tall frame either cut the bottom off or left a band of
         * nothing under it, and which one depended on how long the content happened to be.
         */
        trimToContent: Boolean = false,
        /**
         * The height the FILE NAME carries, when the frame drawn is taller than the phone it stands for: a full-page
         * capture is one tall image, named for the phone it represents (`375x667`), not for its own pixels.
         */
        nameHeight: Int? = null,
        content: @Composable () -> Unit,
    ) {
        // ANIMATIONS OFF, FOR THE WHOLE HARNESS.
        //
        // Two reasons, and the second cost four and a half hours of CI. A frame captured mid
        // animation is not reproducible evidence -- a pulsing dot photographed at whatever phase
        // the clock happened to be in changes between runs. And a composition carrying an
        // animation that never ends never goes idle, so the render never returns.
        //
        // `rememberMotion` reads this setting, which is what a person turning animations off in
        // Settings changes. Setting it here is that same instruction, not a test-only back door.
        //
        // AND IT IS PUT BACK, in `finally`: the setting is process-wide, and a test that changes the
        // device for whatever runs after it is a test with a side effect. Putting it back is NOT
        // enough to make this class safe to share a JVM with -- see "WHY THIS CLASS RUNS IN ITS OWN
        // GRADLE INVOCATION" at the top of the file.
        val resolver = RuntimeEnvironment.getApplication().contentResolver
        val before = Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)
        Settings.Global.putFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 0f)
        try {
            devices.forEach { device ->
                val controller = Robolectric.buildActivity(ComponentActivity::class.java).setup()
                val activity = controller.get()
                val view = ComposeView(activity)
                activity.setContentView(view)
                // Robolectric resets Choreographer between tests, but Compose caches its main
                // frame clock. Use this test's clock so footer measurements and scrolls redraw.
                val frameClock = AndroidUiFrameClock(Choreographer.getInstance())
                view.setParentCompositionContext(
                    view.createLifecycleAwareWindowRecomposer(Dispatchers.Main.immediate + frameClock),
                )
                var widthPx = 0
                var heightPx = 0
                var contentPx = 0
                view.setContent {
                    val cfg = android.content.res.Configuration(LocalConfiguration.current).apply {
                        screenWidthDp = device.width
                        screenHeightDp = device.height
                        this.fontScale = fontScale
                    }
                    // Captured from the composition rather than assumed from the qualifiers, so the
                    // bitmap is the right size whatever density the test host reports.
                    widthPx = with(LocalDensity.current) { device.width.dp.roundToPx() }
                    heightPx = with(LocalDensity.current) { device.safeHeight.dp.roundToPx() }
                    // BOTH, not one. The Configuration is what a composable reading
                    // `LocalConfiguration.fontScale` sees; LocalDensity is what actually sizes an `sp`.
                    // Setting only the first scales nothing -- the same trap the fit harness documents.
                    CompositionLocalProvider(
                        LocalConfiguration provides cfg,
                        LocalDensity provides Density(LocalDensity.current.density, fontScale),
                    ) {
                        Box(
                            Modifier.requiredSize(device.width.dp, device.safeHeight.dp),
                        ) {
                            // A Box hands its child no minimum, so this is the content's natural height.
                            Box(Modifier.onSizeChanged { contentPx = it.height }) { content() }
                        }
                    }
                }
                // Compose schedules its first composition on the main looper; nothing is laid out
                // until it has run.
                settle()
                view.measure(
                    View.MeasureSpec.makeMeasureSpec(widthPx, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(heightPx, View.MeasureSpec.EXACTLY),
                )
                view.layout(0, 0, widthPx, heightPx)
                settle()
                // MORE PASSES, for what the frames after layout change: state an effect sets once its
                // node is laid out -- a frozen fly-out's flight (185 K, 186 H) -- is drawn only a frame
                // or two later. Virtual time, so the frame captured is the same on every run.
                repeat(SETTLE_PASSES) {
                    view.layout(0, 0, widthPx, heightPx)
                    settle()
                }

                if (scrolled != null) {
                    // A pending footer measurement changes maxValue. Flush it before scrolling:
                    // View.layout with the same bounds can defer the work until the bitmap draw.
                    val root = view.getChildAt(0) as RootForTest
                    repeat(2) {
                        root.measureAndLayoutForTest()
                        val delta = if (scrollToTag == null) scrollDelta else {
                            fun find(node: SemanticsNode): SemanticsNode? {
                                if (node.config.getOrNull(SemanticsProperties.TestTag) == scrollToTag) return node
                                return node.children.firstNotNullOfOrNull { find(it) }
                            }
                            val tree = root.semanticsOwner.unmergedRootSemanticsNode
                            val target = checkNotNull(find(tree)) { "Missing $scrollToTag for $ticket $state" }
                            target.positionInRoot.y - tree.positionInRoot.y
                        }
                        scrolled.dispatchRawDelta(delta)
                        settle()
                        view.layout(0, 0, widthPx, heightPx)
                        settle()
                    }
                }

                val shotPx = if (trimToContent) contentPx.coerceIn(1, heightPx) else heightPx
                val bitmap = Bitmap.createBitmap(widthPx, shotPx, Bitmap.Config.ARGB_8888)
                view.draw(Canvas(bitmap))
                val suffix = if (fontScale == 1f) "" else "_fontScale$fontScale"
                val tall = nameHeight ?: if (trimToContent) (shotPx / view.resources.displayMetrics.density).roundToInt() else device.height
                val name = "${ticket}_${state}_${device.width}x$tall$suffix.png"
                written += name
                File(out, name).outputStream().use {
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
                }
                bitmap.recycle()
                // DESTROYED, every render. Left alive, each Activity kept its composition running on the
                // shared main looper -- and one with an animation that never ends (the media step's REC
                // chip) kept that looper busy for whatever ran next in the same JVM: HarnessSelfTest's
                // `waitForIdle` spun for sixty seconds and failed whenever the test forks grouped it after
                // this class (14 Oct 2026, when CheckInFitTest shifted the grouping). It also returns the
                // memory each render held.
                controller.pause().stop().destroy()
            }
        } finally {
            Settings.Global.putFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, before)
        }
    }

    /**
     * Runs the main looper for a BOUNDED slice of virtual time.
     *
     * ─────────────────────────────────────────────────────────────────────────
     * WHY THIS IS NOT `idle()`, WHICH IS WHAT IT USED TO BE
     * ─────────────────────────────────────────────────────────────────────────
     *
     * `idle()` drains the queue until it is EMPTY. A screen carrying an infinite animation never
     * empties it: `rememberInfiniteTransition` re-posts a frame callback every frame, forever, so
     * draining to empty is draining to never.
     *
     * Nothing here hit that until the media step arrived. Its `REC` chip pulses while recording,
     * so states G and I are the first screens in this harness with an animation that does not end
     * -- and the CI run that introduced them spent FOUR AND A HALF HOURS in `testDebugUnitTest`,
     * against about three minutes before. It passed, which is the worst way to fail.
     *
     * `idleFor` advances a VIRTUAL clock by a fixed amount and runs what falls due. Composition and
     * layout are posted immediately and complete in the first frame or two, so the window below is
     * generous for them and finite for everything else. It also makes the captured frame
     * DETERMINISTIC: a pulsing dot photographed at whatever phase the wall clock happened to be in
     * is not reproducible evidence, and evidence that changes between runs is not evidence.
     *
     * This is the harness's bug rather than the chip's. The app is allowed an animation that does
     * not end; a screenshot is not allowed to wait for one.
     */
    private fun settle() {
        // State written outside composition -- in a layout callback, as a measured box is -- reaches
        // the screens only once its writes are announced, which a device does every frame. Announced
        // here, so what a frame would redraw is redrawn before the shutter (the 185 / 186 frozen
        // fly-out frames, 25 Oct 2026).
        androidx.compose.runtime.snapshots.Snapshot.sendApplyNotifications()
        shadowOf(Looper.getMainLooper()).idleFor(SETTLE_MS, TimeUnit.MILLISECONDS)
    }

    // `slot = it` IS NOT OPTIONAL, and leaving it off is why every one of these states rendered
    // ONE photo instead of n. `PhotoGridState.at(index)` matches on `PickedPhoto.slot`, which
    // defaults to 0 -- so a list built without it puts every photo in the first box, `at(1..5)`
    // returns null, and the grid draws one filled tile and five empty ones. Nothing throws and
    // nothing looks broken: an "empty" state and a "four photos" state are the same picture.
//
    // It was found by a drag test, not by looking: only slot 0 could be dragged, because
    // `reorderable` is enabled per slot on `at(index) != null`.
    private fun confirmed(n: Int) =
        List(n) { PickedPhoto(it.toLong(), null, UploadStatus.Confirmed, slot = it) }

    private val onePrompt = listOf(
        SavedPrompt(
            "first_date_usually",
            "Talk about anything real. Not jobs, not pets, not the weather. The thing actually " +
                "on your mind this week. Bring it. I'll listen.",
        ),
    )
    private val threePrompts = onePrompt + listOf(
        SavedPrompt(
            "hill_to_die_on",
            "Showing up. Cancelling last minute isn't a scheduling problem, it's an answer.",
        ),
        SavedPrompt(
            "cross_town_for",
            "A proper conversation. An old cinema. The 8pm walk after a long day.",
        ),
    )

    /**
     * The same screens at the largest system font on the narrowest phone.
     *
     * ─────────────────────────────────────────────────────────────────────────
     * WHY A SECOND SWEEP EXISTS
     * ─────────────────────────────────────────────────────────────────────────
     *
     * Every layout defect in this flow has been found at 320 x 2.0 and at no other combination,
     * and several of them were invisible to `ScreenFitTest` at the same size. A canvas that
     * resolved to zero height drew nothing and clipped nothing. A hint pushed past the end of its
     * own scrolling region sat inside the viewport, so nothing was off the bottom. A chip broke
     * `RECORDED` into `RECORD` and `ED`, which is two legal lines of text.
     *
     * All three were found by looking at a picture. The harness has since learned to catch each of
     * them -- see the canvas check and the scroll-overflow check in `FitHarness` -- but the
     * pictures are what found them, and the Definition of Done ends with somebody looking at the
     * screen for exactly this reason. These are the frames to look at.
     */
    /**
     * Location's state A (SHOWUP-165), the benefit rows as Esma set them on 23 Dec 2026: each title starts level with
     * its pip (a title-only row stays centred on it), the row the taller of the two. The ticket frames, and the
     * narrowest phone at the largest system font, where a layout change bites first.
     */
    @Test
    fun `location's benefit rows, at the ticket frames and the tight case`() {
        shoot("165", "location-ask") { ProfileLocationScreen(LocationState.Ask) }
        shoot("TIGHT", "location-ask", fontScale = 2f, devices = listOf(DEVICES.first { it.width == 320 })) {
            ProfileLocationScreen(LocationState.Ask)
        }
    }

    /**
     * The Search location gate (SHOWUP-188): A, B and C on the Search tab, D over a Likes profile in
     * B as the sheet draws it -- at the ticket's three frames, "A and D at 375 x 667 first". Then the
     * tightest: A and D's A on the narrowest phone at the largest system font.
     */
    @Test
    fun `the location gate, A to D, at the ticket frames and the tight case`() {
        fun gate(state: LocationState, fromLikes: Boolean = false) = @Composable {
            com.showup.profile.LocationGateScreen(
                state = state, tab = if (fromLikes) com.showup.designsystem.Tab.Likes else com.showup.designsystem.Tab.Search,
                likes = 2, onTab = {}, onLikes = {}, onBack = if (fromLikes) ({}) else null,
            )
        }
        shoot("188", "A-never-granted", content = gate(LocationState.Ask))
        shoot("188", "B-off-for-show-up", content = gate(LocationState.Denied))
        shoot("188", "C-off-on-the-phone", content = gate(LocationState.ServicesOff))
        shoot("188", "D-from-likes", content = gate(LocationState.Denied, fromLikes = true))
        val tight = listOf(DEVICES.first { it.width == 320 })
        shoot("TIGHT", "gate-A", fontScale = 2f, devices = tight, content = gate(LocationState.Ask))
        shoot("TIGHT", "gate-D-ask", fontScale = 2f, devices = tight, content = gate(LocationState.Ask, fromLikes = true))
    }

    /**
     * Check-In 05b, Filters v2 (SHOWUP-189): A both switches off, B two genders with age a
     * dealbreaker, C both on -- the remote flag on, at the ticket's three frames, 375 x 667 first --
     * and A with the flag off at 390 x 844, Check-In 05's layout plus the gender change.
     */
    @Test
    fun `filters v2, A to C with the flag on and A with it off`() {
        val a = com.showup.checkin.CheckInFilters(setOf("woman"))
        val b = com.showup.checkin.CheckInFilters(setOf("woman", "non_binary"), 28, 35, ageDealbreaker = true)
        val c = com.showup.checkin.CheckInFilters(
            setOf("woman", "man", "non_binary"), 25, 40, 15, ageDealbreaker = true, distanceDealbreaker = true,
        )
        shoot("189", "A-both-off") { com.showup.checkin.CheckInFiltersScreen(a, dealbreakers = true) }
        shoot("189", "B-two-genders-age-strict") { com.showup.checkin.CheckInFiltersScreen(b, dealbreakers = true) }
        shoot("189", "C-both-strict") { com.showup.checkin.CheckInFiltersScreen(c, dealbreakers = true) }
        shoot("189", "A-flag-off", devices = DEVICES.filter { it.width == 390 && it.inAcceptanceCriteria }) {
            com.showup.checkin.CheckInFiltersScreen(a)
        }
    }

    /**
     * Search 01's interim no-results screen (27 Oct 2026), the kit's search-empty in normal mode: in
     * the Freemium queue and the Premium grid, at the ticket's three frames.
     */
    @Test
    fun `search 01 no results, in the queue and the grid`() {
        shoot("184", "no-results-queue") {
            com.showup.search.SearchProfileScreen(com.showup.search.SearchUiState(loading = false), zone = com.showup.search.SearchSamples.ZONE)
        }
        shoot("184", "no-results-grid") {
            com.showup.search.SearchGridScreen(
                state = GridStates.rest.copy(grid = com.showup.search.PremiumList(loading = false)),
                zone = com.showup.search.SearchSamples.ZONE,
            )
        }
    }

    @Test
    fun `the tight states, at the narrowest phone and the largest system font`() {
        val tight = listOf(DEVICES.first { it.width == 320 })

        shoot("TIGHT", "media-empty", fontScale = 2f, devices = tight) { ProfileMediaScreen() }
        shoot("TIGHT", "media-both", fontScale = 2f, devices = tight) {
            ProfileMediaScreen(
                MediaState(
                    video = MediaArtefact(
                        kind = MediaKind.Video, promptId = "relaxed_and_happy",
                        durationMs = 9_400, localPath = null, remoteId = "v1",
                        status = MediaUploadStatus.Confirmed,
                    ),
                    voice = MediaArtefact(
                        kind = MediaKind.Voice, promptId = "relaxing_sound",
                        durationMs = 14_100, localPath = null, remoteId = "a1",
                        status = MediaUploadStatus.Confirmed,
                    ),
                ),
            )
        }
        shoot("TIGHT", "media-prompt-sheet", fontScale = 2f, devices = tight) {
            ProfileMediaScreen(
                MediaState(
                    sheet = MediaSheet(
                        MediaKind.Video, MediaEntryPoint.SeeThePrompts, openedAtMs = 0L,
                    ),
                ),
            )
        }
        shoot("TIGHT", "media-blocked", fontScale = 2f, devices = tight) {
            ProfileMediaScreen(
                MediaState(access = MediaAccess(microphone = MediaPermission.Blocked)),
                platformLabel = { "Microphone" },
            )
        }
        shoot("TIGHT", "voice-review", fontScale = 2f, devices = tight) {
            MediaCaptureScreen(
                MediaTake(
                    MediaKind.Voice, "relaxing_sound",
                    phase = RecordingPhase.Review, elapsedMs = 14_000,
                ),
            )
        }
        shoot("TIGHT", "voice-recording", fontScale = 2f, devices = tight) {
            MediaCaptureScreen(
                MediaTake(MediaKind.Voice, "relaxing_sound", elapsedMs = 6_000),
            )
        }
        shoot("TIGHT", "video-review", fontScale = 2f, devices = tight) {
            MediaCaptureScreen(
                MediaTake(
                    MediaKind.Video, "relaxed_and_happy",
                    phase = RecordingPhase.Review, elapsedMs = 9_000,
                ),
            )
        }
        // SHOWUP-162. THE COMBINATION THAT HID A REAL BUG for a whole review round: at 320 x 2.0
        // the Premium pill was squeezed to 25dp of the 123 it needed, with the word ellipsised
        // inside a stub of a capsule. Nothing overflowed, so the fit sweep called the screen clean
        // on all seventeen devices at 2.0x -- and it was clean, by every measurement it takes.
        // A picture is what shows it, which is this test's whole argument.
        shoot("TIGHT", "notifications", fontScale = 2f, devices = tight) {
            ProfileNotificationsScreen()
        }

        // Not a media screen. The photo sheet's blocked camera row is where the `Settings` pill
        // and the sentence beside it compete for a 320dp line, and it is the other screen the
        // unmerged-tree harness found a real clipping bug on.
        shoot("TIGHT", "photos-camera-blocked", fontScale = 2f, devices = tight) {
            ProfilePhotosScreen(
                PhotoGridState(photos = confirmed(2)),
                sheetOpen = true,
                camera = CameraAccess.Blocked,
            )
        }
    }

    @Test
    fun `every state of every ticket, at the three frames the tickets name`() {
        // SHOWUP-163 -- four states, at FOUR frames since 28 September 2026. Philipp's update
        // added 393 x 852 to this ticket's evidence ("screenshots of states A, B, C and D at
        // 375 x 667, 390 x 844, 393 x 852 and 430 x 932"), because that is the frame the whole
        // update was for: the screen has to fit on it without scrolling. Added for 163 ONLY --
        // flipping `inAcceptanceCriteria` on the device would put an unrequested fourth image on
        // every other ticket's evidence too. 375 x 667 is additionally shown scrolled to the top
        // and bottom below.
        val reach = frames + DEVICES.first { it.width == 393 && it.height == 852 }
        shoot("SHOWUP-163", "A-default", devices = reach) { ProfileReachabilityScreen() }
        shoot("SHOWUP-163", "B-interest", devices = reach) {
            ProfileReachabilityScreen(
                ReachabilityState(
                    interest = setOf(InterestChannel.AiCall, InterestChannel.WhatsApp),
                ),
            )
        }
        shoot("SHOWUP-163", "C-confirm", devices = reach) {
            ProfileReachabilityScreen(
                ReachabilityState(prompt = DeactivationPrompt.UserTurnedItOff),
            )
        }
        shoot("SHOWUP-163", "D-after-denial", devices = reach) {
            ProfileReachabilityScreen(
                ReachabilityState(prompt = DeactivationPrompt.AfterOsDenial),
            )
        }

        // THE ONE FRAME THE ACCEPTANCE CRITERIA ASK FOR TWICE: "with 375 x 667 shown scrolled to
        // the top and to the bottom". 375 x 667 is the tightest of the three and the only one
        // where this screen scrolls at the default font, so it is the only place a scrolled
        // photograph says anything at all.
        //
        // What the pair has to show together is the criterion: the fine print ends clear of a
        // CTA that has not moved between the two images.
        val tight = DEVICES.filter { it.width == 375 && it.height == 667 }
        val atTop = ScrollState(0)
        val atBottom = ScrollState(0)
        shoot("SHOWUP-163", "A-scrolled-top", devices = tight) {
            ProfileReachabilityScreen(scrollState = atTop)
        }
        shoot("SHOWUP-163", "A-scrolled-bottom", devices = tight, scrolled = atBottom) {
            ProfileReachabilityScreen(scrollState = atBottom)
        }

        // SHOWUP-155 -- one state. The ticket asks for three images and says what to check on the
        // smallest: that the spacer collapsed to about 65 and the headline still fits.
        shoot("SHOWUP-155", "bridge") { ProfileEmbraceScreen(firstName = "Leo") }

        // SHOWUP-156 -- seven states, A through G, in the ticket's own order and lettering.
        shoot("SHOWUP-156", "A-empty") { ProfilePhotosScreen() }
        shoot("SHOWUP-156", "B-partial") {
            ProfilePhotosScreen(PhotoGridState(photos = confirmed(2)))
        }
        shoot("SHOWUP-156", "C-uploading-failed") {
            ProfilePhotosScreen(
                PhotoGridState(
                    photos = listOf(
                        PickedPhoto(0, null, UploadStatus.Confirmed, slot = 0),
                        PickedPhoto(1, null, UploadStatus.InFlight, progress = 0.62f, slot = 1),
                        PickedPhoto(2, null, UploadStatus.Failed, slot = 2),
                    ),
                ),
            )
        }
        shoot("SHOWUP-156", "D-library-blocked") {
            ProfilePhotosScreen(library = LibraryAccess.Blocked)
        }
        shoot("SHOWUP-156", "E-library-can-ask") {
            ProfilePhotosScreen(library = LibraryAccess.CanAsk)
        }
        shoot("SHOWUP-156", "F-source-sheet") {
            ProfilePhotosScreen(PhotoGridState(photos = confirmed(2)), sheetOpen = true)
        }
        shoot("SHOWUP-156", "G-camera-blocked") {
            ProfilePhotosScreen(
                PhotoGridState(photos = confirmed(2)),
                sheetOpen = true,
                camera = CameraAccess.Blocked,
            )
        }

        // SHOWUP-158 -- eight states, A through H.
        shoot("SHOWUP-158", "A-none-saved") { ProfilePromptsScreen() }
        shoot("SHOWUP-158", "B-one-saved") {
            ProfilePromptsScreen(PromptsState(prompts = onePrompt))
        }
        shoot("SHOWUP-158", "C-three-saved") {
            ProfilePromptsScreen(PromptsState(prompts = threePrompts))
        }
        shoot("SHOWUP-158", "D-topic-sheet") {
            ProfilePromptsScreen(PromptsState(prompts = onePrompt, sheet = PromptSheet.Topics))
        }
        shoot("SHOWUP-158", "E-write-empty") {
            ProfilePromptsScreen(PromptsState(sheet = PromptSheet.Write("first_date_usually")))
        }
        shoot("SHOWUP-158", "F-write-mid") {
            ProfilePromptsScreen(
                PromptsState(
                    sheet = PromptSheet.Write("first_date_usually"),
                    drafts = mapOf("first_date_usually" to PROMPT_SAMPLE_MID),
                ),
            )
        }
        shoot("SHOWUP-158", "G-write-at-cap") {
            ProfilePromptsScreen(
                PromptsState(
                    sheet = PromptSheet.Write("first_date_usually"),
                    // EXACTLY 160. A sample one character short is state F wearing state G's
                    // name, which is what the first run of this actually produced.
                    drafts = mapOf("first_date_usually" to PROMPT_SAMPLE_AT_CAP),
                ),
            )
        }
        shoot("SHOWUP-158", "H-write-nudge") {
            ProfilePromptsScreen(
                PromptsState(sheet = PromptSheet.Write("first_date_usually"), nudge = true),
            )
        }

        // ── SHOWUP-161 · the media step, all ten states ─────────────────────
        //
        // "Evidence of done: attach screenshots of all ten states at 375 x 667, 390 x 844 and
        // 430 x 932 -- thirty images." A to F are the media screen and its sheet; G to J are the
        // two capture sub-screens, which have no chrome at all.
        //
        // THE CAPTURE VIEWS RENDER WITHOUT A CAMERA, and that is what these images are for. The
        // viewfinder is a live preview layer that this harness cannot produce, so G and H show the
        // composition over the viewfinder's own dark ground -- which is exactly what the ticket
        // asks these images to prove: "nothing clipped and the primary action fully visible". The
        // scene behind them is the one thing on this screen that is never ours to draw.
        val mediaVideo = MediaArtefact(
            kind = MediaKind.Video, promptId = "relaxed_and_happy", durationMs = 9_400,
            localPath = null, remoteId = "v1", status = MediaUploadStatus.Confirmed,
        )
        val mediaVoice = MediaArtefact(
            kind = MediaKind.Voice, promptId = "relaxing_sound", durationMs = 14_100,
            localPath = null, remoteId = "a1", status = MediaUploadStatus.Confirmed,
        )

        shoot("SHOWUP-161", "A-empty") { ProfileMediaScreen() }
        shoot("SHOWUP-161", "B-video-only") {
            ProfileMediaScreen(MediaState(video = mediaVideo))
        }
        shoot("SHOWUP-161", "C-voice-only") {
            ProfileMediaScreen(MediaState(voice = mediaVoice))
        }
        shoot("SHOWUP-161", "D-both") {
            ProfileMediaScreen(MediaState(video = mediaVideo, voice = mediaVoice))
        }
        shoot("SHOWUP-161", "E-prompts-video") {
            ProfileMediaScreen(
                MediaState(
                    sheet = MediaSheet(
                        MediaKind.Video, MediaEntryPoint.SeeThePrompts, openedAtMs = 0L,
                    ),
                ),
            )
        }
        shoot("SHOWUP-161", "F-prompts-voice") {
            ProfileMediaScreen(
                MediaState(
                    sheet = MediaSheet(
                        MediaKind.Voice, MediaEntryPoint.SeeThePrompts,
                        selectedId = "relaxing_sound", openedAtMs = 0L,
                    ),
                ),
            )
        }
        shoot("SHOWUP-161", "G-video-recording") {
            MediaCaptureScreen(MediaTake(MediaKind.Video, "relaxed_and_happy", elapsedMs = 6_000))
        }
        shoot("SHOWUP-161", "H-video-review") {
            MediaCaptureScreen(
                MediaTake(
                    MediaKind.Video, "relaxed_and_happy",
                    phase = RecordingPhase.Review, elapsedMs = 9_000,
                ),
            )
        }
        shoot("SHOWUP-161", "I-voice-recording") {
            MediaCaptureScreen(MediaTake(MediaKind.Voice, "relaxing_sound", elapsedMs = 4_000))
        }
        shoot("SHOWUP-161", "J-voice-review") {
            MediaCaptureScreen(
                MediaTake(
                    MediaKind.Voice, "relaxing_sound",
                    phase = RecordingPhase.Review, elapsedMs = 14_000,
                ),
            )
        }

        // SHOWUP-162 -- one state, three frames. The ticket asks for exactly three images, each
        // showing all five rows, the lead, the headline and the CTA with nothing clipped and no
        // scroll.
        shoot("SHOWUP-162", "notifications") { ProfileNotificationsScreen() }

        // ── the two PLAYING states ───────────────────────────────────────────────────────────
        //
        // UNDER THEIR OWN PREFIX, so the count below stays exactly 30. That assertion is the
        // ticket's attachment deliverable -- "all ten states at 375, 390 and 430, thirty images" --
        // and padding it with states the ticket does not list would quietly change what is being
        // handed over. It caught this on the first run, which is what it is for.
        //
        // Not in the ticket's ten, because the ticket does not draw them -- it specs a
        // `0:08 / 0:14` readout on the filled voice card and a review screen that "plays back on
        // demand", and draws neither mid-play. They are here because until the playback work they
        // did not exist: the readout was a hardcoded `0:00` and the review waveform sat empty
        // through every play.
        //
        // VOICE ONLY, and that is a real limit rather than an omission. A video mid-play needs a
        // decoder drawing into a surface, and there is none in this harness -- the video card and
        // the video review both fall back to their still frame, which is states B and H. Video
        // playback is confirmable on a device and nowhere else.
        shoot("PLAYING", "voice-card") {
            ProfileMediaScreen(
                MediaState(
                    video = MediaArtefact(
                        kind = MediaKind.Video, promptId = "relaxed_and_happy",
                        durationMs = 9_400, localPath = null, remoteId = "v1",
                        status = MediaUploadStatus.Confirmed,
                    ),
                    voice = MediaArtefact(
                        kind = MediaKind.Voice, promptId = "relaxing_sound",
                        durationMs = 14_100, localPath = null, remoteId = "a1",
                        status = MediaUploadStatus.Confirmed,
                    ),
                    playback = MediaPlayback(
                        kind = MediaKind.Voice, source = PlaybackSource.Card,
                        positionMs = 8_000, durationMs = 14_100,
                    ),
                ),
            )
        }

        shoot("PLAYING", "voice-review") {
            MediaCaptureScreen(
                MediaTake(
                    MediaKind.Voice, "relaxing_sound",
                    phase = RecordingPhase.Review, elapsedMs = 14_000,
                ),
                playback = MediaPlayback(
                    kind = MediaKind.Voice, source = PlaybackSource.Review,
                    positionMs = 9_000, durationMs = 14_000,
                ),
            )
        }

        // The counts the tickets ask for, asserted rather than trusted. A state added to the fit
        // sweep and forgotten here shows up as a number that no longer matches its ticket.
        val produced = written
        assertEquals("SHOWUP-155 asks for 3 images", 3, produced.count { it.startsWith("SHOWUP-155") })
        assertEquals("SHOWUP-156 asks for 21 images", 21, produced.count { it.startsWith("SHOWUP-156") })
        assertEquals("SHOWUP-158 asks for 24 images", 24, produced.count { it.startsWith("SHOWUP-158") })
        // Ten states at three sizes. The eleventh -- the permission row -- is deliberately absent:
        // "Include one capture per permission mode ONCE THE ROW IS SPECCED", and it has no artboard.
        assertEquals("SHOWUP-161 asks for 30 images", 30, produced.count { it.startsWith("SHOWUP-161") })
        // One state at the three frames. SHOWUP-162's evidence line asks for exactly three.
        assertEquals("SHOWUP-162 asks for 3 images", 3, produced.count { it.startsWith("SHOWUP-162") })

        // And an image that is a blank rectangle is not evidence of anything. A real render of one
        // of these screens is tens of kilobytes; an empty one compresses to a few hundred bytes.
        out.listFiles().orEmpty().forEach {
            assertTrue("${it.name} is too small to be a rendered screen", it.length() > 5_000)
        }
        println("EVIDENCE: ${produced.size} images in ${out.absolutePath}")
    }

    /**
     * Interests, Life and Future (SHOWUP-174 to SHOWUP-176), each ticket's own "Evidence of done":
     *
     *   174 -- A, B and C at the three frames, plus 375 x 667 scrolled to the bottom with one group
     *          expanded (frame D): ten images.
     *   175 -- A and B at the three frames, plus 375 x 667 scrolled to the bottom: seven.
     *   176 -- A and B at the three frames, plus 390 x 844 scrolled to the bottom (frame C): seven.
     *
     * Its own test, so its counts are its own: the sweep above counts every other ticket's images.
     */
    @Test
    fun `interests, life and future, the evidence each ticket names`() {
        val se = DEVICES.filter { it.width == 375 && it.height == 667 }
        val mid = DEVICES.filter { it.width == 390 && it.height == 844 }

        shoot("SHOWUP-174", "A-empty") { ProfileInterestsScreen() }
        shoot("SHOWUP-174", "B-two-and-six") { ProfileInterestsScreen(INTERESTS_B) }
        shoot("SHOWUP-174", "C-cap") { ProfileInterestsScreen(INTERESTS_C) }
        val interestsBottom = ScrollState(0)
        shoot("SHOWUP-174", "D-move-open-scrolled-bottom", devices = se, scrolled = interestsBottom) {
            ProfileInterestsScreen(INTERESTS_D, scrollState = interestsBottom)
        }

        shoot("SHOWUP-175", "A-empty") { ProfileLifeNowScreen() }
        shoot("SHOWUP-175", "B-all-answered") { ProfileLifeNowScreen(LIFE_B) }
        val lifeBottom = ScrollState(0)
        shoot("SHOWUP-175", "B-scrolled-bottom", devices = se, scrolled = lifeBottom) {
            ProfileLifeNowScreen(LIFE_B, scrollState = lifeBottom)
        }

        shoot("SHOWUP-176", "A-empty") { ProfileLifeAheadScreen() }
        shoot("SHOWUP-176", "B-all-answered") { ProfileLifeAheadScreen(FUTURE_B) }
        val futureBottom = ScrollState(0)
        shoot("SHOWUP-176", "C-scrolled-bottom", devices = mid, scrolled = futureBottom) {
            ProfileLifeAheadScreen(FUTURE_B, scrollState = futureBottom)
        }

        // The narrowest phone at the largest system font, where every layout defect in this flow
        // has been found: the frames to look at, not counted against the tickets.
        val tightest = DEVICES.filter { it.width == 320 }
        shoot("SHOWUP-174", "C-cap-tight", fontScale = 2f, devices = tightest) { ProfileInterestsScreen(INTERESTS_C) }
        shoot("SHOWUP-175", "B-tight", fontScale = 2f, devices = tightest) { ProfileLifeNowScreen(LIFE_B) }
        shoot("SHOWUP-176", "B-tight", fontScale = 2f, devices = tightest) { ProfileLifeAheadScreen(FUTURE_B) }

        val atTicketSize = written.filter { !it.contains("fontScale") }
        assertEquals("SHOWUP-174 asks for 10 images", 10, atTicketSize.count { it.startsWith("SHOWUP-174") })
        assertEquals("SHOWUP-175 asks for 7 images", 7, atTicketSize.count { it.startsWith("SHOWUP-175") })
        assertEquals("SHOWUP-176 asks for 7 images", 7, atTicketSize.count { it.startsWith("SHOWUP-176") })
        written.forEach { name ->
            assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000)
        }
        println("EVIDENCE 174-176: ${written.size} images in ${out.absolutePath}")
    }

    // ── the 48hrs Check-In (SHOWUP-178 to SHOWUP-183) ──────────────────────────────────────────

    /** The kit's clock: every sheet reads 4:20pm, so Today starts at 5pm. */
    private val kitDays = checkInDays(java.time.LocalDateTime.of(2026, 10, 13, 16, 20))

    /** The sheets' own sample text, frame by frame (06's B, C and D/E). */
    private val upliftTyping = "I have 2 tickets for the Berghain garden tonight and nobody to go with"
    private val upliftContact = "Text me on 0176 2345 6789 and we'll grab a drink tonight"
    private val upliftWritten = "I'll take you on a rafting tour on Wannsee \u2014 picnic included"

    @Test
    fun `the check-in, every frame each ticket names`() {
        val se = DEVICES.filter { it.width == 375 && it.height == 667 }

        // 01: A and B.
        shoot("SHOWUP-178", "A-intro") { CheckInIntroScreen() }
        shoot("SHOWUP-178", "B-gate") { CheckInGateScreen() }

        // 02: A Today picked, B Today empty + the confirm, C Tomorrow empty + toast, D Tomorrow picked.
        val today = gridOf(CheckInStep.Today, kitDays)
        val tomorrow = gridOf(CheckInStep.Tomorrow, kitDays)
        shoot("SHOWUP-179", "A-today-picked") {
            CheckInAvailabilityScreen(
                today, mapOf(18 to SlotTier.Preferred, 19 to SlotTier.Preferred, 20 to SlotTier.Available), false,
            )
        }
        shoot("SHOWUP-179", "B-today-confirm") { CheckInAvailabilityScreen(today, emptyMap(), false, dialogOpen = true) }
        shoot("SHOWUP-179", "C-tomorrow-toast") {
            CheckInAvailabilityScreen(tomorrow, emptyMap(), false, toast = CheckInCopy.TOMORROW_TOAST)
        }
        shoot("SHOWUP-179", "D-tomorrow-picked") {
            CheckInAvailabilityScreen(
                tomorrow, mapOf(12 to SlotTier.Preferred, 13 to SlotTier.Preferred, 19 to SlotTier.Available), false,
            )
        }

        // 03: A nothing selected, B the toast, C one picked.
        shoot("SHOWUP-180", "A-empty") { CheckInMotivationScreen(selected = null) }
        shoot("SHOWUP-180", "B-toast") { CheckInMotivationScreen(selected = null, toast = CheckInCopy.MOTIVATION_TOAST) }
        shoot("SHOWUP-180", "C-picked") { CheckInMotivationScreen(selected = "long_term") }

        // 04: A empty, B the toast, C three picked, D five picked + the max toast, and D scrolled.
        // The sheet's D: Deep conversation, Fun & playful and Free evening picked, Calm idle; the
        // other two are activities scrolled out of view.
        val five = setOf("coffee_chat", "sunset", "deep_talk", "playful", "no_rush")
        shoot("SHOWUP-181", "A-empty") { CheckInVibeScreen(picked = emptySet()) }
        shoot("SHOWUP-181", "B-toast") { CheckInVibeScreen(picked = emptySet(), toast = CheckInCopy.VIBE_TOAST_EMPTY) }
        shoot("SHOWUP-181", "C-three") { CheckInVibeScreen(picked = setOf("coffee_chat", "playful", "no_rush")) }
        shoot("SHOWUP-181", "D-five-max") { CheckInVibeScreen(picked = five, toast = CheckInCopy.VIBE_TOAST_MAX) }
        val vibeBottom = ScrollState(0)
        shoot("SHOWUP-181", "D-scrolled-end", devices = se, scrolled = vibeBottom) {
            CheckInVibeScreen(picked = five, toast = CheckInCopy.VIBE_TOAST_MAX, groupsScroll = vibeBottom)
        }

        // 05: A pre-filled (both age thumbs at the ends), B no gender + toast, C narrowed.
        shoot("SHOWUP-182", "A-prefilled") { CheckInFiltersScreen(CheckInFilters(genders = setOf("woman"))) }
        shoot("SHOWUP-182", "B-no-gender") {
            CheckInFiltersScreen(CheckInFilters(genders = emptySet()), toast = CheckInCopy.FILTERS_TOAST)
        }
        shoot("SHOWUP-182", "C-narrowed") {
            CheckInFiltersScreen(CheckInFilters(setOf("woman", "non_binary"), minAge = 25, maxAge = 35, distanceKm = 15))
        }

        // 06: A empty, B typing (the keyboard is the OS's -- a device recording shows it), C blocked
        // + toast, D saving, E save failed.
        shoot("SHOWUP-183", "A-empty") { CheckInUpliftScreen(text = "") }
        shoot("SHOWUP-183", "B-typing") { CheckInUpliftScreen(text = upliftTyping) }
        shoot("SHOWUP-183", "C-blocked") {
            CheckInUpliftScreen(text = upliftContact, blocked = true, toast = CheckInCopy.CONTACT_ERROR)
        }
        shoot("SHOWUP-183", "D-saving") { CheckInUpliftScreen(text = upliftWritten, saving = true) }
        shoot("SHOWUP-183", "E-failed") { CheckInUpliftScreen(text = upliftWritten, saveFailed = true) }

        // The narrowest phone at the largest system font, where every layout defect has been found.
        val tightest = DEVICES.filter { it.width == 320 }
        shoot("CHECKIN", "intro-tight", fontScale = 2f, devices = tightest) { CheckInIntroScreen() }
        shoot("CHECKIN", "gate-tight", fontScale = 2f, devices = tightest) { CheckInGateScreen() }
        shoot("CHECKIN", "today-tight", fontScale = 2f, devices = tightest) {
            CheckInAvailabilityScreen(today, mapOf(18 to SlotTier.Preferred), false)
        }
        shoot("CHECKIN", "confirm-tight", fontScale = 2f, devices = tightest) {
            CheckInAvailabilityScreen(today, emptyMap(), false, dialogOpen = true)
        }
        shoot("CHECKIN", "motivation-tight", fontScale = 2f, devices = tightest) { CheckInMotivationScreen(selected = "long_term") }
        shoot("CHECKIN", "vibe-tight", fontScale = 2f, devices = tightest) { CheckInVibeScreen(picked = five) }
        shoot("CHECKIN", "filters-tight", fontScale = 2f, devices = tightest) {
            CheckInFiltersScreen(CheckInFilters(setOf("woman", "non_binary"), minAge = 25, maxAge = 35, distanceKm = 15))
        }
        shoot("CHECKIN", "uplift-tight", fontScale = 2f, devices = tightest) {
            CheckInUpliftScreen(text = upliftContact, blocked = true)
        }

        val atTicketSize = written.filter { !it.contains("fontScale") }
        assertEquals("SHOWUP-178 asks for 6 images", 6, atTicketSize.count { it.startsWith("SHOWUP-178") })
        assertEquals("SHOWUP-179 asks for 12 images", 12, atTicketSize.count { it.startsWith("SHOWUP-179") })
        assertEquals("SHOWUP-180 asks for 9 images", 9, atTicketSize.count { it.startsWith("SHOWUP-180") })
        assertEquals("SHOWUP-181 asks for 12 images and D scrolled", 13, atTicketSize.count { it.startsWith("SHOWUP-181") })
        assertEquals("SHOWUP-182 asks for 9 images", 9, atTicketSize.count { it.startsWith("SHOWUP-182") })
        assertEquals("SHOWUP-183 asks for 15 images", 15, atTicketSize.count { it.startsWith("SHOWUP-183") })
        written.forEach { name ->
            assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000)
        }
        println("EVIDENCE 178-183: ${written.size} images in ${out.absolutePath}")
    }

    // The Likes badge (SHOWUP-186 part 2) on the gate's bar: nothing at 0, then a digit, two digits
    // and the cap, where the pill is widest. One frame is enough -- the bar is the same at every size.
    @Test
    fun `the tab bar's likes badge, from none to the cap`() {
        val iphone = DEVICES.filter { it.width == 390 && it.height == 844 }
        listOf(0, 3, 42, 120).forEach { n ->
            shoot("SEARCH-SHELL", "likes-$n", devices = iphone) { CheckInGateScreen(likes = n) }
        }
        assertEquals(4, written.size)
        println("EVIDENCE SEARCH-SHELL: ${written.size} images in ${out.absolutePath}")
    }

    // SHOWUP-184's evidence of done: "screenshots of A, B, C, D and F at 375 x 667, 390 x 844 and
    // 430 x 932 (fifteen images), plus E as a full-length capture at 390 wide".
    @Test
    fun `the search profile, every frame the ticket names`() {
        val zone = com.showup.search.SearchSamples.ZONE
        val rest = com.showup.search.SearchSamples.rest()
        val draft = com.showup.search.messageDraft("Leonie", "today")
        shoot("SHOWUP-184", "A-rest") { com.showup.search.SearchProfileScreen(rest, zone) }
        shoot("SHOWUP-184", "B-be-sure") {
            com.showup.search.SearchProfileScreen(rest.copy(sheet = com.showup.search.LikeSheet.Confirm), zone)
        }
        shoot("SHOWUP-184", "C-message") {
            com.showup.search.SearchProfileScreen(rest.copy(sheet = com.showup.search.LikeSheet.Message, draft = draft), zone)
        }
        shoot("SHOWUP-184", "D-minimum") {
            com.showup.search.SearchProfileScreen(com.showup.search.SearchSamples.rest(com.showup.search.SearchSamples.MINIMUM), zone)
        }
        shoot("SHOWUP-184", "F-coach") { com.showup.search.SearchProfileScreen(rest.copy(coach = true), zone) }
        // E: the whole stack, top bar to TabBar, unscrolled -- the sheet's `tall` frame. Cream painted
        // here because the screen's frame, which paints it, is what this capture leaves out.
        val tall = listOf(Device("full length", 390, 8000, 0, 0))
        shoot("SHOWUP-184", "E-full", devices = tall, trimToContent = true) {
            androidx.compose.foundation.layout.Column(Modifier.background(com.showup.designsystem.Cream)) {
                com.showup.search.SearchTopBar(likes = 2, onLikes = {}, onFilters = {})
                com.showup.search.SearchProfileStack(
                    profile = com.showup.search.SearchSamples.FULL,
                    viewer = com.showup.search.SearchSamples.VIEWER,
                    zone = zone, playback = null, player = null, onOpenPhoto = {}, onTogglePlay = {},
                )
                com.showup.designsystem.TabBar(active = com.showup.designsystem.Tab.Search, onTab = {}, likes = 2)
            }
        }
        val atTicketSize = written.filter { it.startsWith("SHOWUP-184") && !it.contains("E-full") }
        assertEquals("SHOWUP-184 asks for 15 images", 15, atTicketSize.size)
        assertTrue(written.any { it.contains("E-full") })
        written.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
        println("EVIDENCE 184: ${written.size} images in ${out.absolutePath}")
    }

    // SHOWUP-185's evidence of done: "screenshots of A-K at 375 x 667, 390 x 844 and 430 x 932
    // (thirty-three images; K frozen with the same 440 ms offset)".
    @Test
    fun `the Premium grid, every frame the ticket names`() {
        val zone = com.showup.search.SearchSamples.ZONE
        val grid: @Composable (com.showup.search.SearchUiState, Int?) -> Unit = { s, freeze ->
            com.showup.search.SearchGridScreen(state = s, zone = zone, freezeLeavingMs = freeze)
        }
        val profile: @Composable (com.showup.search.SearchUiState) -> Unit = { s -> com.showup.search.SearchProfileScreen(s, zone) }
        shoot("SHOWUP-185", "A-rest") { grid(GridStates.rest, null) }
        shoot("SHOWUP-185", "B-gone-and-not-now") { grid(GridStates.b, null) }
        shoot("SHOWUP-185", "C-profile") { profile(GridStates.c) }
        shoot("SHOWUP-185", "D-be-sure") { profile(GridStates.d) }
        shoot("SHOWUP-185", "E-be-sure-mutual") { profile(GridStates.e) }
        shoot("SHOWUP-185", "F-closed-in-place") { grid(GridStates.f, null) }
        shoot("SHOWUP-185", "G-undo-toast") { grid(GridStates.g, null) }
        shoot("SHOWUP-185", "H-sorry-matched") { profile(GridStates.h) }
        shoot("SHOWUP-185", "I-sorry-no-overlap") { profile(GridStates.i) }
        shoot("SHOWUP-185", "J-rechecked") { grid(GridStates.j, null) }
        shoot("SHOWUP-185", "K-fly-out-440ms") { grid(GridStates.k, 440) }
        val images = written.filter { it.startsWith("SHOWUP-185") }
        assertEquals("SHOWUP-185 asks for 33 images", 33, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
        println("EVIDENCE 185: ${images.size} images in ${out.absolutePath}")
    }

    // SHOWUP-186's evidence of done: "screenshots of A-J at 375 x 667, 390 x 844 and 430 x 932
    // (thirty images; H frozen at 440 ms), plus the Search grid showing the four-tab bar with a badge".
    @Test
    fun `the Likes tab, every frame the ticket names`() {
        val zone = com.showup.search.SearchSamples.ZONE
        val likes: @Composable (com.showup.search.SearchUiState, Int?) -> Unit = { s, freeze ->
            com.showup.search.LikesReceivedScreen(state = s, zone = zone, freezeLeavingMs = freeze)
        }
        val profile: @Composable (com.showup.search.SearchUiState) -> Unit = { s -> com.showup.search.SearchProfileScreen(s, zone) }
        shoot("SHOWUP-186", "A-likes-tab") { likes(LikesStates.rest, null) }
        shoot("SHOWUP-186", "B-profile") { profile(LikesStates.b) }
        shoot("SHOWUP-186", "C-be-sure-mutual") { profile(LikesStates.c) }
        shoot("SHOWUP-186", "D-undo-toast") { likes(LikesStates.d, null) }
        shoot("SHOWUP-186", "E-too-late") { likes(LikesStates.e, null) }
        shoot("SHOWUP-186", "F-out-of-time") { likes(LikesStates.f, null) }
        shoot("SHOWUP-186", "G-no-likes-yet") { likes(LikesStates.g, null) }
        shoot("SHOWUP-186", "H-fly-out-440ms") { likes(LikesStates.h, 440) }
        shoot("SHOWUP-186", "I-sorry") { profile(LikesStates.i) }
        shoot("SHOWUP-186", "J-not-now") { likes(LikesStates.j, null) }
        shoot("SHOWUP-186", "search-grid-four-tab-bar") {
            com.showup.search.SearchGridScreen(state = GridStates.rest, zone = zone)
        }
        val images = written.filter { it.startsWith("SHOWUP-186") }
        assertEquals("SHOWUP-186 asks for 30 images plus the grid at three sizes", 33, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
        println("EVIDENCE 186: ${images.size} images in ${out.absolutePath}")
    }

    /**
     * The grid and the Likes tab where they are tightest: the 320-wide Fold cover screen at a common
     * enlarged type and at the largest. The fit sweep measures what it can -- text cut at its foot,
     * nodes off the screen -- but not a single line cut at its END, which only a picture shows.
     */
    @Test
    fun `the Premium grid and the Likes tab, at the narrowest phone and enlarged type`() {
        val zone = com.showup.search.SearchSamples.ZONE
        val tight = listOf(DEVICES.first { it.width == 320 })
        for (scale in listOf(1.3f, 2f)) {
            shoot("TIGHT", "185-grid", fontScale = scale, devices = tight) {
                com.showup.search.SearchGridScreen(state = GridStates.b, zone = zone)
            }
            shoot("TIGHT", "185-profile-confirm-date", fontScale = scale, devices = tight) {
                com.showup.search.SearchProfileScreen(GridStates.c, zone)
            }
            shoot("TIGHT", "185-sorry", fontScale = scale, devices = tight) {
                com.showup.search.SearchProfileScreen(GridStates.h, zone)
            }
            shoot("TIGHT", "186-likes", fontScale = scale, devices = tight) {
                com.showup.search.LikesReceivedScreen(state = LikesStates.d, zone = zone)
            }
            shoot("TIGHT", "186-closed", fontScale = scale, devices = tight) {
                com.showup.search.LikesReceivedScreen(state = LikesStates.e, zone = zone)
            }
        }
    }

    /**
     * Date 01, the Date screen (SHOWUP-193): A, B and C at the three frames the evidence names, and D
     * -- the full scroll -- as its top (which is A) and its end, the footer over the last cards.
     */
    @Test
    fun `SHOWUP-193 the Date screen, A B C and the end of D`() {
        val zone = java.time.ZoneId.of("Europe/Berlin")
        val meet = java.time.Instant.parse("2026-11-03T18:00:00Z")
        val unlock = java.time.Instant.parse("2026-11-03T16:30:00Z")
        val date = com.showup.date.ActiveDate(
            id = "d1", meetAt = meet, meetDay = "today", unlockAt = unlock, coordinateOpen = false,
            place = com.showup.date.DatePlace("Cafe Krone", "Oranienstrasse 42, Kreuzberg"),
            match = com.showup.date.DateMatch("u2", "Leonie", 28, "Neukölln", 1, null, ShowUpRecord(4, 5)),
            motivationYou = "long_term", motivationThem = "long_term",
            sharedVibes = listOf("coffee_chat", "nature_walk", "playful", "deep_talk"),
            sharedInterests = listOf("reading", "brunch", "hiking"),
            unread = null, chatTutorialSeen = false,
        )
        val a = com.showup.date.DateUi(date, java.time.Instant.parse("2026-11-03T14:55:00Z"), loading = false)
        val b = com.showup.date.DateUi(date, java.time.Instant.parse("2026-11-03T16:42:00Z"), loading = false)
        val c = com.showup.date.DateUi(
            date.copy(unread = com.showup.date.DateUnread(1, com.showup.chat.ChatReason.RunningLate, "Running about 10 min late — sorry! Almost there.", java.time.Instant.parse("2026-11-03T16:42:00Z"))),
            java.time.Instant.parse("2026-11-03T16:42:20Z"),
            loading = false,
        )
        shoot("SHOWUP-193", "A-announced") { com.showup.date.DateScreen(a, zone) }
        // The Date 01 update (SHOWUP-212): A once with the one Change meet time pill on.
        val aPill = com.showup.date.DateUi(date.copy(changeAllowed = true), java.time.Instant.parse("2026-11-03T14:55:00Z"), loading = false)
        shoot("SHOWUP-193", "A-change-pill") { com.showup.date.DateScreen(aPill, zone) }
        shoot("SHOWUP-193", "B-available") { com.showup.date.DateScreen(b, zone) }
        shoot("SHOWUP-193", "C-unread") { com.showup.date.DateScreen(c, zone) }
        val end = androidx.compose.foundation.ScrollState(0)
        shoot("SHOWUP-193", "D-end", scrolled = end) { com.showup.date.DateScreen(a, zone, scroll = end) }
        // D as the sheet draws it: every section in order, the footer at the foot of the scroll. The
        // kit's `tall` phone takes the content's height; this frame is that height, so nothing scrolls.
        val tall = listOf(Device("full length", 390, 2350, 0, 0))
        shoot("SHOWUP-193", "D-full", devices = tall) { com.showup.date.DateScreen(a, zone) }
        // The pill sits low in the locked card, under the pinned bar in the frames above: the full
        // length shows it where it is.
        shoot("SHOWUP-193", "A-change-pill-full", devices = tall) { com.showup.date.DateScreen(aPill, zone) }
        // The match's profile, read-only (12), and the first read failing -- the two states this
        // ticket adds that the sheet does not draw.
        shoot("SHOWUP-193", "E-profile") {
            com.showup.search.SearchProfileScreen(
                state = com.showup.search.SearchUiState(loading = false, queue = listOf(com.showup.search.SearchSamples.FULL.copy(showUp = com.showup.designsystem.ShowUpRecord(4, 5)))),
                zone = zone, readOnly = true, backLabel = com.showup.date.DateCopy.PROFILE_BACK,
                disabledTabs = com.showup.date.DATE_LOCKED_TABS, disabledHint = com.showup.date.DateCopy.TAB_HINT,
            )
        }
        shoot("SHOWUP-193", "F-failed") {
            com.showup.date.DateScreen(com.showup.date.DateUi(now = a.now, loading = false, failed = com.showup.api.CallFailure.Network), zone)
        }
        // THE EXTREMES (the 4 Nov 2026 device audit), to be looked at, not only measured: the smallest
        // screen (an iPhone SE with Display Zoom; an Android at its largest display size) at the
        // largest type, the end of its scroll there, and the widest phone (an unfolded Fold 7).
        val smallest = listOf(EDGE_DEVICES.first { it.width == 320 })
        val widest = listOf(EDGE_DEVICES.first { it.width == 984 })
        // Since SHOWUP-211 "checked in" is the viewer's own I'm here (the image keeps its name).
        val checkedIn = com.showup.date.DateUi(date.copy(imHere = com.showup.imhere.hereAt(meet, you = true)), b.now, loading = false)
        shoot("SHOWUP-193", "G-A", fontScale = 2f, devices = smallest) { com.showup.date.DateScreen(a, zone) }
        shoot("SHOWUP-193", "G-C", fontScale = 2f, devices = smallest) { com.showup.date.DateScreen(c, zone) }
        shoot("SHOWUP-193", "G-checked-in", fontScale = 2f, devices = smallest) { com.showup.date.DateScreen(checkedIn, zone) }
        val smallEnd = androidx.compose.foundation.ScrollState(0)
        shoot("SHOWUP-193", "G-D-end", fontScale = 2f, devices = smallest, scrolled = smallEnd) {
            com.showup.date.DateScreen(a, zone, scroll = smallEnd)
        }
        shoot("SHOWUP-193", "I-widest", devices = widest) { com.showup.date.DateScreen(a, zone) }
    }

    /** SHOWUP-215's evidence: Date 11's frames A to L at the three sizes the criteria name -- 36 images. */
    @Test
    fun `SHOWUP-215 call it off together, A to L`() {
        val before = written.size
        for (id in 'A'..'L') shoot("SHOWUP-215", "$id") { com.showup.date.calloff.CallOffSamples.frame(id.toString()) }
        val images = written.drop(before)
        assertEquals("A to L at the three frames", 36, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
    }

    /**
     * SHOWUP-194's evidence: A to E at the three frames the acceptance criteria name. The frames are the
     * spec sheet's (`ScreenChatOpen` with its seeds, [com.showup.chat.ChatSamples]); F to H and K went with
     * End the date (Date 11). And, added 9 Nov 2026: I and J at 390 x 844, and D at 375 x 667 at the
     * largest text size.
     */
    @Test
    fun `SHOWUP-194 the coordinate chat, A to H`() {
        val zone = java.time.ZoneId.of("Europe/Berlin")
        val samples = com.showup.chat.ChatSamples
        val chat: @Composable (com.showup.chat.ChatUi) -> Unit = { ui ->
            com.showup.chat.ChatScreen(ui, zone, {}, { _, _ -> }, {}, {}, {}, {}, {}, {}, {})
        }
        val before = written.size
        val mid = frames.filter { it.width == 390 && it.height == 844 }
        val small = frames.filter { it.width == 375 && it.height == 667 }
        assertEquals("the 390 x 844 and 375 x 667 frames", listOf(1, 1), listOf(mid.size, small.size))
        shoot("SHOWUP-194", "I-load-failed", devices = mid) { chat(samples.I) }
        shoot("SHOWUP-194", "J-send-failed", devices = mid) { chat(samples.J) }
        shoot("SHOWUP-194", "D-cancel-guide-largest", fontScale = 2f, devices = small) { chat(samples.D) }
        shoot("SHOWUP-194", "A-tutorial") { com.showup.chat.ChatTutorialScreen("Leonie", onOpen = {}, onBack = {}) }
        shoot("SHOWUP-194", "B-start") { chat(samples.B) }
        shoot("SHOWUP-194", "C-thread") { chat(samples.C) }
        shoot("SHOWUP-194", "D-cancel-guide") { chat(samples.D) }
        shoot("SHOWUP-194", "E-thread") { chat(samples.E) }
        // C to E with the bottom taken by a keyboard-sized stand-in: the harness has no IME, and only the
        // evidence simulates one -- the thread absorbs the height, the dock sits on the keys.
        for ((name, ui) in listOf("C-thread" to samples.C, "D-cancel-guide" to samples.D, "E-thread" to samples.E)) {
            shoot("SHOWUP-194", "$name-keyboard") {
                androidx.compose.foundation.layout.Column(androidx.compose.ui.Modifier.fillMaxSize()) {
                    androidx.compose.foundation.layout.Box(androidx.compose.ui.Modifier.weight(1f)) { chat(ui) }
                    androidx.compose.foundation.layout.Box(
                        androidx.compose.ui.Modifier.fillMaxWidth().height(291.dp)
                            .background(androidx.compose.ui.graphics.Color(0xFFD1D3D9)),
                    )
                }
            }
        }
        val images = written.drop(before)
        assertEquals("I and J, D at the largest type, A to E at the three frames, and C to E over a keyboard", 27, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
    }

    /** SHOWUP-196's evidence: the frames SHOWUP-221 left as built, at the three frames, named `<letter>-<name>`. */
    @Test
    fun `SHOWUP-196 change meet time, the frames 221 left as built`() {
        val names = listOf(
            "C" to "sent-waiting", "D" to "date-yours-waiting", "E" to "request-chat-open", "G" to "agreed",
            "I" to "locked-pill", "K" to "suggest-failed", "L" to "agree-failed", "L-thread" to "agree-failed-in-chat",
        )
        val before = written.size
        for ((letter, name) in names) shoot("SHOWUP-196", "$letter-$name") { com.showup.change.ChangeSamples.frame(letter) }
        assertRendered(before, 24)
    }

    /**
     * SHOWUP-220's evidence: A to F at 375 x 667 and 390 x 844 (and 430 x 932). The frames are [com.showup.chat.ChatUpdateSamples].
     */
    @Test
    fun `SHOWUP-220 the coordinate chat after End the date, A to F`() {
        val names = listOf(
            "A" to "start-seven-chips", "B" to "arrived-runs-im-here", "C" to "guide-time-open", "D" to "guide-time-closed",
            "E" to "call-off-card", "F" to "after-meet-time",
        )
        val before = written.size
        for ((letter, name) in names) shoot("SHOWUP-220", "$letter-$name") { com.showup.chat.ChatUpdateSamples.frame("220$letter") }
        assertRendered(before, 18)
    }

    /** SHOWUP-221's evidence: A to G at the three frames (the ticket asks F at 390 x 844 only). */
    @Test
    fun `SHOWUP-221 change meet time only, A to G`() {
        val names = listOf(
            "A" to "time-picker", "B" to "received", "C" to "you-kept", "D" to "they-kept", "E" to "expired",
            "F" to "request-chat-locked", "G" to "early-card-first",
        )
        val before = written.size
        for ((letter, name) in names) shoot("SHOWUP-221", "$letter-$name") { com.showup.change.ChangeSamples.frame("221$letter") }
        assertRendered(before, 21)
    }

    private fun assertRendered(before: Int, count: Int) {
        val images = written.drop(before)
        assertEquals("every frame at the three sizes", count, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
    }

    /**
     * SHOWUP-213's evidence: A to J and L at the three frames the acceptance criteria name -- 33 images, named
     * `<letter>-<name>` (the iOS twin writes the same names). K is Date 03's sheet, which that ticket's evidence holds.
     * The frames are [com.showup.date.end.DateEndSamples], the ticket's kit props. E, F and L are taller than the
     * 375 x 667 frame: the sheet scrolls inside its shell and its buttons are reachable by that scroll (asserted in
     * DateEndFitTest), so those three are photographed scrolled to their end, where the CTAs are.
     */
    @Test
    fun `SHOWUP-213 end the date and report a problem, A to J and L`() {
        val names = listOf(
            "A" to "end-date-locked", "B" to "did-you-meet", "C" to "thanks-for-showing-up", "D" to "met-for-a-fact",
            "E" to "not-here-before-meet-10", "F" to "not-here-from-meet-10", "G" to "thanks-for-waiting",
            "H" to "end-failed", "I" to "report-a-problem", "J" to "report-met-for-a-fact", "L" to "not-comfortable",
        )
        val before = written.size
        for ((letter, name) in names) {
            if (letter in setOf("E", "F", "L")) {
                val end = androidx.compose.foundation.ScrollState(0)
                shoot("SHOWUP-213", "$letter-$name", scrolled = end) { com.showup.date.end.DateEndSamples.frame(letter, scroll = end) }
            } else {
                shoot("SHOWUP-213", "$letter-$name") { com.showup.date.end.DateEndSamples.frame(letter) }
            }
        }
        val images = written.drop(before)
        assertEquals("eleven frames at the three sizes", 33, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
    }

    /** K after meet + 30 (Esma): no opens-at line, no I'm here, only the title and Not now. One phone, the 390 x 844 frame. */
    @Test
    fun `SHOWUP-213 K after meet plus 30`() {
        shoot("SHOWUP-213", "K-after-meet-30", devices = frames.filter { it.width == 390 }) {
            com.showup.date.end.DateEndSamples.frame("K-late")
        }
    }

    /** I after meet + 30 with no I'm here of yours (Philipp, 21 Dec 2026): one row, `I don't feel comfortable`. Three sizes. */
    @Test
    fun `SHOWUP-213 I after meet plus 30`() {
        shoot("SHOWUP-213", "I-after-meet-30") { com.showup.date.end.DateEndSamples.frame("I-late") }
    }

    /**
     * SHOWUP-214's evidence: A to H at the three frames -- 24 images -- and A again at 390 x 844 from the top of the
     * sheet (1 more). A to E are driven to the end of the sheet's scroll, where the message, the buttons and the warning
     * sit below a short phone's fold; F, G and H are driven to the end of the outcome column, where the CTA is. The top
     * of the sheet is the extra image, so the portrait and the title are seen as well.
     */
    @Test
    fun `SHOWUP-214 cancel my date, A to H`() {
        val names = listOf(
            "A" to "sheet-chat-locked", "B" to "message-written", "C" to "sheet-chat-open", "D" to "from-meet-minus-45",
            "E" to "cancel-failed", "F" to "cancelled-by-you", "G" to "partner-cancelled", "H" to "partner-cancelled-you-were-here",
        )
        val before = written.size
        for ((letter, name) in names) {
            val end = androidx.compose.foundation.ScrollState(0)
            shoot("SHOWUP-214", "$letter-$name", scrolled = end) { com.showup.date.cancel.CancelSamples.frame(letter, scroll = end) }
        }
        val images = written.drop(before)
        assertEquals("eight frames at the three sizes", 24, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
        // The top of the sheet, once, at the reference's own size.
        // Robolectric reports the keyboard as up, so the shell holds the sheet at its end (the IME rule): the top shot
        // pushes the scroll back to 0 once the layout is settled.
        val top = androidx.compose.foundation.ScrollState(0)
        shoot("SHOWUP-214", "A-sheet-top", scrolled = top, scrollDelta = -100_000f, devices = frames.filter { it.width == 390 }) {
            com.showup.date.cancel.CancelSamples.frame("A", scroll = top)
        }
    }

    /**
     * SHOWUP-217's evidence: Date 08's frames A to E at the three frames the ticket names -- 15 images -- in the variant that
     * ships (flow 10 not built: `Find your next date`), and E again at 375 x 667 scrolled to the end: E is the only frame whose
     * rows run past that phone (A to D need no scroll there), and its CTA stays pinned under them.
     */
    @Test
    fun `SHOWUP-217 what the other side sees, A to E`() {
        val frames = listOf(
            "A-not-confirmed" to com.showup.date.PartnerScreen.EndedNotConfirmed,
            "B-didnt-find" to com.showup.date.PartnerScreen.EndedDidntFind,
            "C-met" to com.showup.date.PartnerScreen.EndedMet,
            "D-confirmed-you" to com.showup.date.PartnerScreen.ConfirmedYou,
            "E-uncomfortable" to com.showup.date.PartnerScreen.EndedUncomfortable,
        )
        val tight = DEVICES.filter { it.width == 375 && it.height == 667 }
        val before = written.size
        for ((name, screen) in frames) shoot("SHOWUP-217", name) { com.showup.date.partnerend.PartnerEndedSamples.frame(screen, reviews = false) }
        val end = ScrollState(0)
        shoot("SHOWUP-217", "E-uncomfortable-scrolled-end", devices = tight, scrolled = end) {
            com.showup.date.partnerend.PartnerEndedSamples.frame(com.showup.date.PartnerScreen.EndedUncomfortable, scroll = end, reviews = false)
        }
        val images = written.drop(before)
        assertEquals("five frames at the three sizes, E once scrolled to the end", 16, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
    }

    /**
     * SHOWUP-218's evidence: Date 09's five cases at the three frames the ticket names (15), in the variant that ships, and A to
     * C again as flow 10 will draw them (9). SHOWUP-219's: Date 12's three cases at 390 x 844 (the harness's three sizes, 9).
     */
    @Test
    fun `SHOWUP-218 and 219, a date the server closed`() {
        val before = written.size
        for ((letter, case) in "ABCDE".toList().zip(com.showup.date.EndCase.entries)) {
            shoot("SHOWUP-218", "$letter-${case.wire}") { com.showup.date.partnerend.PartnerEndedSamples.closed(case, reviews = false) }
            if (letter < 'D') shoot("SHOWUP-218", "$letter-${case.wire}-with-reviews") { com.showup.date.partnerend.PartnerEndedSamples.closed(case, reviews = true) }
        }
        for ((letter, case) in "ABC".toList().zip(com.showup.date.EndCase.entries.drop(5))) {
            shoot("SHOWUP-219", "$letter-${case.wire}") { com.showup.date.partnerend.PartnerEndedSamples.closed(case) }
        }
        val images = written.drop(before)
        assertEquals("218: 15 shipped and 9 with reviews; 219: 9", 33, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
    }

    /**
     * SHOWUP-201's evidence: Date 10, Match Mate's card on the Date screen scrolled to it, at the three frames the
     * ticket names -- 3 images -- and once more at 375 x 667 with the longest question of the seed (ib_024), the one
     * that grows the panel, to show nothing clipped (1 more).
     */
    @Test
    fun `SHOWUP-201 Match Mate ice breakers`() {
        val tight = DEVICES.filter { it.width == 375 && it.height == 667 }
        val short = com.showup.date.matchmate.MatchMateSamples.SHORT.text
        val longest = com.showup.date.matchmate.MatchMateSamples.LONGEST.text
        val before = written.size
        val end = ScrollState(0)
        shoot("SHOWUP-201", "match-mate", scrolled = end) { com.showup.date.matchmate.MatchMateSamples.dateFrame(short, end) }
        val endLong = ScrollState(0)
        shoot("SHOWUP-201", "ib_024", devices = tight, scrolled = endLong) {
            com.showup.date.matchmate.MatchMateSamples.dateFrame(longest, endLong)
        }
        // The Definition of Done's two extremes: the longest question at the narrowest phone (320 x 686, where it wraps
        // past three lines and the panel grows), and the default card at the widest (440 x 956).
        val narrowest = DEVICES.filter { it.width == 320 && it.height == 686 }
        val widest = DEVICES.filter { it.width == 440 && it.height == 956 }
        val endNarrow = ScrollState(0)
        shoot("SHOWUP-201", "ib_024", devices = narrowest, scrolled = endNarrow) {
            com.showup.date.matchmate.MatchMateSamples.dateFrame(longest, endNarrow)
        }
        val endWide = ScrollState(0)
        shoot("SHOWUP-201", "match-mate", devices = widest, scrolled = endWide) {
            com.showup.date.matchmate.MatchMateSamples.dateFrame(short, endWide)
        }
        val images = written.drop(before)
        assertEquals("the card at the three sizes, the longest question at 375 x 667 and 320 x 686, the card at 440 x 956", 6, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
    }

    /**
     * SHOWUP-201's edge screens, looked at rather than only measured: the longest question on the shortest and
     * narrowest classes the fit matrix lists (iPhone SE in Display Zoom, a split-screen half, a Fold cover screen), and
     * on the widest (both unfolded foldables and a portrait tablet). One image each.
     */
    @Test
    fun `SHOWUP-201 Match Mate on the edge screens`() {
        val names = setOf(
            "iPhone SE, Display Zoom", "split screen, top half", "Galaxy Z Fold 5, cover screen",
            "unfolded foldable, Fold 5 / 6 class", "unfolded foldable, Fold 7", "Android tablet, portrait",
        )
        val edge = EDGE_DEVICES.filter { it.name in names }
        assertEquals("every named edge screen exists in the matrix", names.size, edge.size)
        val longest = com.showup.date.matchmate.MatchMateSamples.LONGEST.text
        val before = written.size
        val end = ScrollState(0)
        shoot("SHOWUP-201", "edge-ib_024", devices = edge, scrolled = end) {
            com.showup.date.matchmate.MatchMateSamples.dateFrame(longest, end)
        }
        val images = written.drop(before)
        assertEquals("one image per edge screen", names.size, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
    }

    /**
     * SHOWUP-211's evidence: Date 03, I'm here -- the frames the ticket names, A, E, H, J, K, N, O and Q, at the three
     * frames its acceptance criteria name (24 images), and A and K at the largest system text size (Android's 200 %) on
     * 390 x 844 and 375 x 667, where the copy wraps and the footer grows most, with A's column end there (5 more). The frames are
     * `ImHereSamples.frame`, the ticket's kit props -- the same picture the States page opens and ImHereFitTest measures.
     * The pictures show each frame at rest: ImHereFitTest asserts that on these three phones every line of the sheet's,
     * the scanner's, the bar's and N's card's copy and the primary action lie wholly inside what is visible.
     */
    @Test
    fun `SHOWUP-211 I'm here, A E H J K N O and Q, and A and K at the largest type`() {
        val names = listOf(
            "A" to "im-here-bar", "E" to "no-location-fix", "H" to "your-code-first-to-tap", "J" to "partner-is-here-guard",
            "K" to "after-your-im-here", "N" to "what-the-other-person-sees", "O" to "scan-their-code", "Q" to "you-are-both-here",
        )
        val before = written.size
        for ((letter, name) in names) shoot("SHOWUP-211", "$letter-$name") { com.showup.imhere.ImHereSamples.frame(letter) }
        // A and K at the largest type on 390 x 844 and 375 x 667, the footer pinned on both (the ticket: it grows and the
        // scroll above absorbs it). A is also photographed scrolled to its end on 375 x 667: the column's last item clears
        // the grown footer.
        val largest = DEVICES.filter { (it.width == 390 && it.height == 844) || (it.width == 375 && it.height == 667) }
        for ((letter, name) in names.filter { it.first in setOf("A", "K") }) {
            shoot("SHOWUP-211", "$letter-$name-largest-text", fontScale = 2f, devices = largest) { com.showup.imhere.ImHereSamples.frame(letter) }
        }
        val end = ScrollState(0)
        shoot("SHOWUP-211", "A-im-here-bar-largest-text-scrolled-end", fontScale = 2f, devices = largest.filter { it.width == 375 }, scrolled = end) {
            com.showup.imhere.ImHereSamples.frame("A", scroll = end)
        }
        val images = written.drop(before)
        assertEquals("eight frames at the three sizes, A and K at the largest type on two, A's end on one", 29, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
    }

    /**
     * SHOWUP-212's evidence (Date 01 update, R17): A, B, G, J, H and I at 390 x 844 (six images) and D, the full scroll,
     * at 375 x 667, 390 x 844 and 430 x 932, scrolled to its end (three). The kit props are the spec sheet's, in
     * [com.showup.date.DateUpdateSamples].
     */
    @Test
    fun `SHOWUP-212 the Date screen update, A B G J H I and the end of D`() {
        val phone = DEVICES.filter { it.width == 390 && it.height == 844 }
        val before = written.size
        for ((letter, name) in listOf("A" to "locked-pill", "B" to "available-im-here-bar", "G" to "after-your-im-here", "J" to "call-off-request")) {
            shoot("SHOWUP-212", "$letter-$name", devices = phone) { com.showup.date.DateUpdateSamples.frame(letter) }
        }
        // H and I are the quiet-line frames: scrolled to the end (following the final maxValue), so the Match Mate card,
        // the quiet line in the link's place and the footer are in view; the top of the screen stays as an extra.
        for ((letter, name) in listOf("H" to "you-suggested-another-time", "I" to "you-cant-make-it")) {
            val tail = ScrollState(0)
            shoot("SHOWUP-212", "$letter-$name", devices = phone, scrolled = tail) { com.showup.date.DateUpdateSamples.frame(letter, tail) }
            assertEquals("$letter must reach the quiet line above the footer", tail.maxValue, tail.value)
            shoot("SHOWUP-212", "$letter-top", devices = phone) { com.showup.date.DateUpdateSamples.frame(letter) }
        }

        // The ticket's subject in view: A scrolled until the line and the pill clear the pinned bar.
        shoot("SHOWUP-212", "A-pill-visible", devices = phone) { com.showup.date.DateUpdateSamples.frame("A-pill") }
        val three = DEVICES.filter { (it.width == 375 && it.height == 667) || (it.width == 390 && it.height == 844) || (it.width == 430 && it.height == 932) }
        assertEquals("the three frames exist", 3, three.size)
        val end = ScrollState(0)
        shoot("SHOWUP-212", "D-end", devices = three, scrolled = end) { com.showup.date.DateUpdateSamples.frame("D-end", end) }

        // D as a FULL-PAGE capture (the ticket's frame): ONE tall image of the whole column, hero to Cancel my date, with the
        // sticky footer and the TabBar at its bottom. The window is made exactly as tall as the content needs (the phone's
        // own height plus how far the phone scrolls), so nothing scrolls and nothing is cut. Named for the phone it stands for.
        val density = RuntimeEnvironment.getApplication().resources.displayMetrics.density
        for (device in three) {
            val probe = ScrollState(0)
            shoot("SHOWUP-212", "D-probe", devices = listOf(device), scrolled = probe) { com.showup.date.DateUpdateSamples.frame("D-end", probe) }
            written.removeAt(written.lastIndex)
            File(out, "SHOWUP-212_D-probe_${device.width}x${device.height}.png").delete()
            val extraDp = kotlin.math.ceil(probe.maxValue / density).toInt()
            assertTrue("D scrolls on ${device}: its full page is taller than the phone", extraDp > 0)
            val tallDevice = device.copy(name = device.name + " full page", height = device.height + extraDp)
            val whole = ScrollState(0)
            shoot("SHOWUP-212", "D-full", devices = listOf(tallDevice), nameHeight = device.height) { com.showup.date.DateUpdateSamples.frame("D-end", whole) }
            assertEquals("the full page does not scroll at ${device.width} x ${device.height}", 0, whole.maxValue)
        }
        val images = written.drop(before)
        assertEquals("six frames, H and I again at their tops, A with its pill in view, D's end on three and D's full page on three", 15, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
        // Both files pass the size check even when the scroll never reaches the drawn frame.
        val locked = File(out, images.single { it.contains("_A-locked-pill_") })
        val scrolled = File(out, images.single { it.contains("_A-pill-visible_") })
        assertTrue("A must scroll to reveal Change meet time", !locked.readBytes().contentEquals(scrolled.readBytes()))
    }
    /**
     * SHOWUP-216's evidence (Date 03 addendum 1): frame A (Precise location is off) at 375 x 667 and 390 x 844, its partner
     * variant (`Scan {name}'s code`) at 390 x 844, B (the {name}-is-here card after meet + 30) and C (the location step
     * with its fourth row) at both; then addendum 2's D (the bar after meet + 30, nobody here) and E (`Show my code`) at
     * both -- eleven images. The frames are [com.showup.imhere.ImHereSamples.addendum].
     */
    @Test
    fun `SHOWUP-216 the I'm here addendum, A A-partner B and C`() {
        val small = DEVICES.filter { it.width == 375 && it.height == 667 }
        val phone = DEVICES.filter { it.width == 390 && it.height == 844 }
        val both = small + phone
        assertEquals(1, small.size)
        assertEquals(1, phone.size)
        val before = written.size
        shoot("SHOWUP-216", "A-precise-off", devices = both) { com.showup.imhere.ImHereSamples.addendum("A") }
        shoot("SHOWUP-216", "A-partner", devices = phone) { com.showup.imhere.ImHereSamples.addendum("A-partner") }
        // B scrolled until the card clears the pinned bar (as 212's H and I were), so Scan and Open chat are in view on both.
        val closedCard = ScrollState(0)
        shoot("SHOWUP-216", "B-after-meet-30", devices = both, scrolled = closedCard,
            scrollToTag = com.showup.date.DATE_ARRIVAL_TAG) { com.showup.imhere.ImHereSamples.addendum("B", scroll = closedCard) }
        shoot("SHOWUP-216", "C-location-step", devices = both) { com.showup.imhere.ImHereSamples.addendum("C") }
        shoot("SHOWUP-216", "D-bar-after-window", devices = both) { com.showup.imhere.ImHereSamples.addendum("D") }
        shoot("SHOWUP-216", "E-show-my-code", devices = both) { com.showup.imhere.ImHereSamples.addendum("E") }
        val images = written.drop(before)
        assertEquals("A at two sizes, A-partner at one, B to E at two", 11, images.size)
        images.forEach { name -> assertTrue("$name is too small to be a rendered screen", File(out, name).length() > 5_000) }
    }
}
