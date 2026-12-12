/*
 * ImHereAnalyticsTest.kt
 * ShowUp · the four client events against events.json 1.4.38 (SHOWUP-211)
 *
 * The payload keys are read from `design_handoff_showup/tracking/events.json`, so a property the taxonomy adds or
 * drops fails here. The two retired events and `wrapup` are checked absent; the forbidden fields are checked absent
 * from every payload.
 */
package com.showup.imhere

import com.showup.profile.Stamp
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class ImHereAnalyticsTest {
    private val taxonomy: JsonObject by lazy {
        Json.parseToJsonElement(File("../../../../design_handoff_showup/tracking/events.json").readText()).jsonObject
    }

    private fun event(name: String): JsonObject? = taxonomy["families"]!!.jsonArray
        .flatMap { family -> family.jsonObject["events"]?.jsonArray.orEmpty() }
        .map { it.jsonObject }
        .firstOrNull { it["name"]?.jsonPrimitive?.content == name }

    private fun specKeys(name: String): List<String> =
        event(name)!!["payload"]!!.jsonArray.map { it.jsonObject["name"]!!.jsonPrimitive.content }

    private val stampKeys = Stamp.of(0).keys

    /** One of every event, as the view model sends them. */
    private val samples = listOf(
        ImHereAnalytics.confirmSubmitted("d1", ImHereEntry.CoordinateCard, -4),
        ImHereAnalytics.checkFailed("d1", ImHereFailReason.TooFar, -3),
        ImHereAnalytics.codeShown("d1", ImHereCodeReason.Fallback, 2),
        ImHereAnalytics.partnerConfirmShown("d1", 12),
    )

    @Test
    fun `the taxonomy is 1_4_38 and each event is the client's`() {
        assertEquals("1.4.38", taxonomy["taxonomy_version"]!!.jsonPrimitive.content)
        for (name in ImHereAnalytics.EVENTS) {
            assertEquals(name, "client", event(name)!!["source"]!!.jsonPrimitive.content)
        }
        // The fifth, the server's: never sent from here.
        assertEquals("server", event("arrival_confirmed")!!["source"]!!.jsonPrimitive.content)
        assertFalse("arrival_confirmed" in ImHereAnalytics.EVENTS)
    }

    @Test
    fun `every payload is exactly the taxonomy's keys, in its order, plus the stamp`() {
        assertEquals(ImHereAnalytics.EVENTS, samples.map { it.first })
        for ((name, payload) in samples) {
            assertEquals(name, specKeys(name) + stampKeys, payload.keys.toList())
        }
    }

    @Test
    fun `the values are the registry's wire values`() {
        val (_, submitted) = samples[0]
        assertEquals("d1", submitted["date_id"])
        assertEquals("coordinate_card", submitted["entry"])
        assertEquals(-4, submitted["minutes_vs_start"])
        assertEquals(0, submitted["sensitivity_class"])
        assertEquals("too_far", samples[1].second["reason"])
        assertEquals("fallback", samples[2].second["reason"])
        assertEquals(12, samples[3].second["minutes_vs_start"])
    }

    @Test
    fun `the retired events are not in the taxonomy and not here`() {
        for (retired in listOf("arrival_confirm_shown", "arrival_undone")) {
            assertEquals(retired, null, event(retired))
            assertFalse(retired in ImHereAnalytics.EVENTS)
        }
        assertFalse(ImHereEntry.entries.any { it.wire == "wrapup" })
    }

    @Test
    fun `no payload carries a place, a distance, the code or the other person`() {
        val forbidden = Regex("(?i)lat|lng|lon|coord|accura|distan|metre|meter|location|code|token|partner|user|other")
        for ((name, payload) in samples) {
            for (key in payload.keys) assertFalse("$name carries $key", forbidden.containsMatchIn(key))
        }
        assertTrue(samples.all { (_, p) -> p.values.none { it is Double || it is Float } })
    }
}
