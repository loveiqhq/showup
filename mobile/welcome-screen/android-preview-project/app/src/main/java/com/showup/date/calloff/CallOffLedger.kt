/*
 * CallOffLedger.kt
 * ShowUp · the requester's own F to I move, kept on the phone per date (SHOWUP-215)
 *
 * The server keeps `kept` whether the requester then chose Keep the date or never answered the declined card, so
 * "the requester has moved on" is a client fact, like the chat's received ledger. iOS's `CallOffLedger.swift` is the twin.
 */
package com.showup.date.calloff

import android.content.Context

interface CallOffLedger {
    fun kept(dateId: String): Boolean
    fun markKept(dateId: String)
}

class SharedPrefsCallOffLedger(context: Context) : CallOffLedger {
    private val prefs = context.getSharedPreferences("showup_calloff_kept", Context.MODE_PRIVATE)
    override fun kept(dateId: String): Boolean = prefs.getBoolean(dateId, false)
    override fun markKept(dateId: String) = prefs.edit().putBoolean(dateId, true).apply()
}

/** In memory: previews and tests. */
class InMemoryCallOffLedger : CallOffLedger {
    private val kept = mutableSetOf<String>()
    override fun kept(dateId: String): Boolean = dateId in kept
    override fun markKept(dateId: String) { kept += dateId }
}
