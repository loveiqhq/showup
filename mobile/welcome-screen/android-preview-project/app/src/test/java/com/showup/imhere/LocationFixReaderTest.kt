/*
 * LocationFixReaderTest.kt
 * ShowUp · which providers I'm here asks, in what order, and which fix it keeps (SHOWUP-216, addendum 1 A3)
 *
 * The platform call cannot run here; the two decisions around it can. A balanced-power fix failed the 100 m rule for
 * people who were really there, so the order and the API 30 fallback are pinned in every combination.
 */
package com.showup.imhere

import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LocationFixReaderTest {
    private val fused = "fused"
    private val gps = "gps"
    private val network = "network"

    @Test
    fun `API 31 and up asks fused alone where it exists, else network then GPS as API 30 does`() {
        for (sdk in listOf(31, 36)) {
            for (hasFused in listOf(true, false)) for (gpsOn in listOf(true, false)) for (networkOn in listOf(true, false)) {
                // GPS alone indoors may not answer inside the 10 s bound: network first, GPS when it is not good enough.
                val expected = if (hasFused) listOf(fused) else listOfNotNull(network.takeIf { networkOn }, gps.takeIf { gpsOn })
                assertEquals("sdk=$sdk fused=$hasFused gps=$gpsOn network=$networkOn", expected, providerOrder(sdk, hasFused, gpsOn, networkOn))
            }
        }
    }

    @Test
    fun `API 30 asks network first, then GPS, each only while on, and never fused`() {
        for (hasFused in listOf(true, false)) {
            assertEquals(listOf(network, gps), providerOrder(30, hasFused, gpsOn = true, networkOn = true))
            assertEquals(listOf(network), providerOrder(30, hasFused, gpsOn = false, networkOn = true))
            assertEquals(listOf(gps), providerOrder(30, hasFused, gpsOn = true, networkOn = false))
            assertEquals(emptyList<String>(), providerOrder(30, hasFused, gpsOn = false, networkOn = false))
        }
    }

    @Test
    fun `a fix is good enough to stop at only with an accuracy of 100 m or better`() {
        assertTrue(accurateEnough(fixOf(8.0)))
        assertTrue(accurateEnough(fixOf(100.0)))
        assertFalse(accurateEnough(fixOf(100.5)))
        assertFalse(accurateEnough(fixOf(null)))
    }

    @Test
    fun `API 30 - a good network fix ends it, GPS is not asked`() = runTest {
        val good = fixOf(20.0)
        val asked = mutableListOf<String>()
        assertEquals(good, pickFix(listOf(network, gps)) { asked += it; if (it == network) good else fixOf(5.0) })
        assertEquals(listOf(network), asked)
    }

    @Test
    fun `API 30 - a missing, coarse or unmeasured network fix asks GPS, and GPS's fresh fix stands`() = runTest {
        val fromGps = fixOf(250.0) // stands as it is: the rules, not the reader, turn it into E
        for (net in listOf(null, fixOf(1500.0), fixOf(null))) {
            val asked = mutableListOf<String>()
            assertEquals("network=$net", fromGps, pickFix(listOf(network, gps)) { asked += it; if (it == network) net else fromGps })
            assertEquals(listOf(network, gps), asked)
        }
    }

    @Test
    fun `API 30 - no GPS fix falls back to the network fix, or nothing`() = runTest {
        val coarse = fixOf(1500.0)
        assertEquals(coarse, pickFix(listOf(network, gps)) { if (it == network) coarse else null })
        assertNull(pickFix(listOf(network, gps)) { null })
    }

    @Test
    fun `one provider's fresh fix stands as it is, and no provider is no fix`() = runTest {
        val coarse = fixOf(1500.0)
        assertEquals(coarse, pickFix(listOf(fused)) { coarse })
        assertNull(pickFix(listOf(gps)) { null })
        assertNull(pickFix(emptyList()) { error("nothing to ask") })
    }

    private fun fixOf(accuracyM: Double?) = LocationFix(52.5186, 13.3761, accuracyM)
}
