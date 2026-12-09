/*
 * BothHereLedger.kt
 * ShowUp · Q is shown once per person per date on a device (SHOWUP-211, R10)
 *
 * One boolean slot per date, `su.imhere.q.<dateId>` ([bothHereSlot]), the same idea as Match Mate's deck slot. Kept
 * so a reopen, a refresh or the other phone's late scan never shows "You're both here" a second time; a Q that was
 * open when the app went away is not restored (the slot is written when Q is shown, not when it is closed).
 * iOS's `BothHereLedger.swift` is the twin.
 */
package com.showup.imhere

import android.content.Context

interface BothHereLedger {
    /** Q was already shown for [dateId] on this device. */
    fun seen(dateId: String): Boolean

    fun markSeen(dateId: String)
}

class SharedPrefsBothHereLedger(context: Context) : BothHereLedger {
    private val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // A slot of the wrong type is read as not seen: Q shows once more rather than the screen failing.
    override fun seen(dateId: String): Boolean = try {
        prefs.getBoolean(bothHereSlot(dateId), false)
    } catch (e: ClassCastException) {
        false
    }

    override fun markSeen(dateId: String) {
        prefs.edit().putBoolean(bothHereSlot(dateId), true).apply()
    }

    internal companion object {
        const val PREFS = "showup_im_here"
    }
}

/** A ledger in memory. Previews and tests. */
class InMemoryBothHereLedger : BothHereLedger {
    private val seen = mutableSetOf<String>()
    override fun seen(dateId: String): Boolean = dateId in seen
    override fun markSeen(dateId: String) {
        seen += dateId
    }
}
