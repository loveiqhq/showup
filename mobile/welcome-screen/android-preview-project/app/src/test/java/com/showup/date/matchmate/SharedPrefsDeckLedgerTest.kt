/*
 * SharedPrefsDeckLedgerTest.kt
 * ShowUp · the kept deck's slot: its JSON, one slot, and a damaged slot reading as none (SHOWUP-201, R3)
 * iOS's `testTheUserDefaultsLedgerKeepsOneSlotAndAMalformedSlotIsNil` is the twin.
 */
package com.showup.date.matchmate

import android.app.Application
import android.content.Context
import androidx.test.core.app.ApplicationProvider
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class SharedPrefsDeckLedgerTest {
    private val app = ApplicationProvider.getApplicationContext<Application>()
    private val prefs = app.getSharedPreferences("showup_match_mate", Context.MODE_PRIVATE)
    private val ledger = SharedPrefsDeckLedger(app)

    @Before
    fun setUp() { prefs.edit().clear().commit() }

    @After
    fun tearDown() { prefs.edit().clear().commit() }

    @Test
    fun `a saved deck loads back equal`() {
        assertNull(ledger.load())
        val deck = Deck("d1", listOf("a", "b"), 1)
        ledger.save(deck)
        assertEquals(deck, ledger.load())
    }

    @Test
    fun `there is one slot, a second save replaces the first`() {
        ledger.save(Deck("d1", listOf("a", "b"), 1))
        val second = Deck("d2", listOf("c"), 0)
        ledger.save(second)
        assertEquals(second, ledger.load())
        assertEquals(setOf("su.icebreakers"), prefs.all.keys)
    }

    @Test
    fun `malformed JSON in the slot reads as none`() {
        prefs.edit().putString("su.icebreakers", "{not json").commit()
        assertNull(ledger.load())
    }

    @Test
    fun `a value of the wrong type reads as none`() {
        prefs.edit().putInt("su.icebreakers", 7).commit()
        assertNull(ledger.load())
    }

    @Test
    fun `clear empties the slot`() {
        ledger.save(Deck("d1", listOf("a"), 0))
        ledger.clear()
        assertNull(ledger.load())
        assertEquals(emptySet<String>(), prefs.all.keys)
    }
}
