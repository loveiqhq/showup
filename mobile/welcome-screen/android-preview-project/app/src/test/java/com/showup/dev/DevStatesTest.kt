/*
 * DevStatesTest.kt
 * ShowUp · the developer menu's States page opens a real frame for every entry (debug only)
 *
 * The page lists [DEV_STATES]; the gallery draws them. A state added to one and not the other would be
 * a menu row that opens nothing -- the gallery says "Unknown state" for it, and this fails.
 */
package com.showup.dev

import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.runComposeUiTest
import com.showup.welcome.FlowScreen
import com.showup.profile.LocationArrival
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@OptIn(ExperimentalTestApi::class)
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w600dp-h1200dp-xhdpi")
class DevStatesTest {

    @Test
    fun `every States entry opens a frame of its own`() {
        DEV_STATES.forEach { state ->
            runComposeUiTest {
                setContent { CheckInGalleryFrame(state.id) }
                waitForIdle()
                assertEquals("${state.id} has no frame", 0, onAllNodesWithText("Unknown state", substring = true).fetchSemanticsNodes().size)
            }
        }
    }

    @Test
    fun `the States page lists every frame the tickets name, once`() {
        assertEquals(DEV_STATES.size, DEV_STATES.map { it.id }.toSet().size)
        val perTicket = DEV_STATES.groupingBy { it.id.take(3) }.eachCount()
        // 193: the sheet's A, B, C and D's end, plus the two states it adds (the read-only profile
        // and a first read that failed).
        // 194: the sheet's A to D, I and J (E, F, G, H and K went with End the date, SHOWUP-215).
        // 215: A to L, all live, and the two walks for the recordings (Leonie agrees, no answer).
        // 195 is retired (SHOWUP-211 R2): its nine frames are gone.
        // 196: C, D, E, G, I, K and L, the frames SHOWUP-221 left as built (A, B, F, H, J, M and N went with places or are 221's).
        // 220: A to F (G is 221's row). 221: A to G.
        // 197 is retired (SHOWUP-213 rebuilt Date 06): its ten frames are gone. 213: A to L, K being Date 03's sheet inside Report. 214 (rebuilt 198): A to H. 217: A to E and the chat variant of C. 218: A to E and C in the chat. 219: A to C and the delete refusal (a picture). 201: Match Mate, the seed, the longest question, a list of 3, and no list.
        // 212: the Date 01 update's A, B, G, J, H, I and D's end, all live.
        // 216: the Date 03 addendum's A, A with {name} here, B, D (all live; D is addendum 2's bar) and C (the location step, still).
        // 211: the table's A to Q, `Tap I'm here first` inside and before the window (dev only, R15), and the date location gate.
        assertEquals(mapOf("178" to 2, "179" to 5, "180" to 3, "181" to 5, "182" to 3, "183" to 5, "184" to 10, "193" to 6, "194" to 6, "196" to 7, "213" to 12, "214" to 8, "217" to 6, "218" to 6, "219" to 4, "201" to 4, "211" to 20, "212" to 7, "215" to 14, "216" to 5, "220" to 6, "221" to 7), perTicket)
    }

    @Test
    fun `signed out, a Check-In row opens on the test server and other account screens still refuse`() {
        val off = LocationArrival.Skip
        assertTrue(devJump(FlowScreen.CheckInToday, signedIn = false, notificationsAsk = true, oldAndroid = false, location = off) is DevJump.TestServer)
        assertTrue(devJump(FlowScreen.CheckInGate, signedIn = false, notificationsAsk = true, oldAndroid = false, location = off) is DevJump.TestServer)
        assertEquals(DevJump.NeedsLogIn, devJump(FlowScreen.ProfileHeight, signedIn = false, notificationsAsk = true, oldAndroid = false, location = off))
        assertEquals(DevJump.TestServer(FlowScreen.CheckInToday), devJump(FlowScreen.CheckInToday, signedIn = true, notificationsAsk = true, oldAndroid = false, location = off))
    }
}
