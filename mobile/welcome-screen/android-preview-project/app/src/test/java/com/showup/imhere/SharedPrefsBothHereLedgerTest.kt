/*
 * SharedPrefsBothHereLedgerTest.kt
 * ShowUp · Q's once-per-date slot on the device: `su.imhere.q.<dateId>` (SHOWUP-211, R10)
 */
package com.showup.imhere

import android.app.Application
import android.content.Context
import androidx.test.core.app.ApplicationProvider
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class SharedPrefsBothHereLedgerTest {
    private val app = ApplicationProvider.getApplicationContext<Application>()
    private val prefs = app.getSharedPreferences(SharedPrefsBothHereLedger.PREFS, Context.MODE_PRIVATE)

    @Before
    fun setUp() { prefs.edit().clear().commit() }

    @After
    fun tearDown() { prefs.edit().clear().commit() }

    @Test
    fun `a date's slot is set once Q is shown, and survives a new ledger`() {
        val ledger = SharedPrefsBothHereLedger(app)
        assertFalse(ledger.seen("d1"))
        ledger.markSeen("d1")
        assertTrue(ledger.seen("d1"))
        assertTrue(SharedPrefsBothHereLedger(app).seen("d1"))
        assertFalse("one slot per date", ledger.seen("d2"))
        assertEquals(setOf("su.imhere.q.d1"), prefs.all.keys)
    }

    @Test
    fun `a slot of the wrong type reads as not seen`() {
        prefs.edit().putString("su.imhere.q.d1", "yes").commit()
        assertFalse(SharedPrefsBothHereLedger(app).seen("d1"))
    }
}
