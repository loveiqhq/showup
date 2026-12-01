/*
 * DeckLedger.kt
 * ShowUp · the deck kept on the phone, one slot (SHOWUP-201, R3)
 *
 * One slot, `su.icebreakers`, because a person has one active date. Kept so leaving the app or the
 * process dying does not shuffle the question away; cleared when the date ends. The shape of
 * `ReceivedLedger`. iOS's `DeckLedger.swift` is the twin.
 */
package com.showup.date.matchmate

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

interface DeckLedger {
    fun load(): Deck?
    fun save(deck: Deck)
    fun clear()
}

class SharedPrefsDeckLedger(context: Context) : DeckLedger {
    private val prefs = context.getSharedPreferences("showup_match_mate", Context.MODE_PRIVATE)

    override fun load(): Deck? {
        // A damaged slot is no slot: the deck is shuffled again rather than the screen failing. That includes a
        // value of the wrong type, which getString throws on, so the read is inside the try.
        return try {
            val raw = prefs.getString(KEY, null) ?: return null
            val json = JSONObject(raw)
            val order = json.getJSONArray("order").let { a -> List(a.length()) { a.getString(it) } }
            Deck(json.getString("dateId"), order, json.getInt("pos"))
        } catch (e: Exception) {
            null
        }
    }

    override fun save(deck: Deck) {
        val json = JSONObject().put("dateId", deck.dateId).put("order", JSONArray(deck.order)).put("pos", deck.pos)
        prefs.edit().putString(KEY, json.toString()).apply()
    }

    override fun clear() {
        prefs.edit().remove(KEY).apply()
    }

    private companion object {
        const val KEY = "su.icebreakers"
    }
}

/** A ledger in memory. Previews and tests. */
class InMemoryDeckLedger : DeckLedger {
    private var kept: Deck? = null
    override fun load(): Deck? = kept
    override fun save(deck: Deck) { kept = deck }
    override fun clear() { kept = null }
}
