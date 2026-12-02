/*
 * ReviewAnswersTest.kt
 * ShowUp · `complete()`, the reset rules and the payload builder (SHOWUP-203)
 *
 * The oracle below is `complete` from `screen-rating-reference.jsx` transcribed with the reference's own strings
 * ('On time' | 'Late' | 'No' | null), and the table pins the same rules by hand with the reference line each comes from.
 */
package com.showup.review

import com.showup.api.ApiJson
import com.showup.api.generated.model.SubmitReviewDto
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ReviewAnswersTest {

    private val both = ReviewAnswers(selfAttendance = Attendance.OnTime, partnerAttendance = Attendance.OnTime)

    /** Both on time, everything shown answered with Yes and a vibe. */
    private val full = both.withMetPlace(YesNo.Yes).withMetTime(YesNo.Yes).withVibe(0)

    // ── complete(): by hand, reference lines named ────────────────────────────────────────────

    private data class Row(val why: String, val answers: ReviewAnswers, val expected: Boolean)

    private val table = listOf(
        Row("nothing answered: `!has(youTime) || !has(sheTime)` -> false", ReviewAnswers(), false),
        Row("only Q1: the same line", ReviewAnswers(selfAttendance = Attendance.OnTime), false),
        Row("only Q2: the same line", ReviewAnswers(partnerAttendance = Attendance.OnTime), false),
        Row("both on time, nothing else: `has(metPlace)` fails", both, false),
        Row("place, time, vibe all answered Yes: complete", full, true),
        Row("charms never block: the same with charms picked", full.withCharmToggled("spark"), true),
        Row("vibe missing: `vibe != null` fails", both.withMetPlace(YesNo.Yes).withMetTime(YesNo.Yes), false),
        Row("time missing", both.withMetPlace(YesNo.Yes).withVibe(1), false),
        Row("place missing", both.withMetTime(YesNo.Yes).withVibe(2), false),
        Row("place No, blank text: `placeName.trim() !== ''` fails", full.withMetPlace(YesNo.No), false),
        Row("place No, spaces only: trim", full.withMetPlace(YesNo.No).withPlaceText("   "), false),
        Row("place No with text: complete", full.withMetPlace(YesNo.No).withPlaceText("Cafe"), true),
        Row("time No, no time: `has(actualTime)` fails", full.withMetTime(YesNo.No), false),
        Row("time No with a time: complete", full.withMetTime(YesNo.No).withTimeText("19:35"), true),
        Row("Late asks place, time and vibe like On time", ReviewAnswers(Attendance.Late, Attendance.Late), false),
        Row("Late with all answers is complete (follow-ups under Late are Review 02)", full.withSelfAttendance(Attendance.Late), true),
        Row("`if (selfNo) return true` with no other answer", ReviewAnswers(Attendance.No, Attendance.OnTime), true),
        Row("selfNo with partner Late", ReviewAnswers(Attendance.No, Attendance.Late), true),
        Row("both No: selfNo wins", ReviewAnswers(Attendance.No, Attendance.No), true),
        Row("partner No (Review 02's waiting branch): attendance only here", ReviewAnswers(Attendance.OnTime, Attendance.No), true),
        Row("a time that is not HH:mm is no answer (the server would refuse it)", full.withMetTime(YesNo.No).copy(timeText = "7pm"), false),
    )

    @Test
    fun `the hand table`() {
        for (r in table) assertEquals(r.why, r.expected, complete(r.answers))
    }

    /** The reference's `complete`, line for line, on the strings the reference uses. */
    private fun oracle(
        you: String?, she: String?, metPlace: String?, placeName: String, metTime: String?, actualTime: String, vibe: Int?,
    ): Boolean {
        fun has(v: Any?) = v != null && v != ""
        if (!has(you) || !has(she)) return false
        val selfNo = you == "No"
        if (selfNo) return true
        if (she == "No") return true // Review 02's branch: nothing more is asked here
        return has(metPlace) && (metPlace != "No" || placeName.trim() != "") &&
            has(metTime) && (metTime != "No" || has(actualTime)) && vibe != null
    }

    @Test
    fun `every combination of attendance, place, time, vibe and charms matches the reference`() {
        val att = listOf<Attendance?>(null, Attendance.OnTime, Attendance.Late, Attendance.No)
        val yn = listOf<YesNo?>(null, YesNo.Yes, YesNo.No)
        val places = listOf("", "   ", "Cafe")
        val times = listOf("", "19:35")
        val vibes = listOf<Int?>(null, 0, 1, 2)
        val charms = listOf(emptySet<String>(), setOf("spark"))
        fun s(a: Attendance?) = when (a) { null -> null; Attendance.OnTime -> "On time"; Attendance.Late -> "Late"; Attendance.No -> "No" }
        fun s(y: YesNo?) = when (y) { null -> null; YesNo.Yes -> "Yes"; YesNo.No -> "No" }
        var n = 0
        for (a in att) for (p in att) for (mp in yn) for (pt in places) for (mt in yn) for (tt in times) for (v in vibes) for (c in charms) {
            // Built by the constructor, not the withX functions: the rule must hold for ANY state, hidden answers included.
            val answers = ReviewAnswers(a, p, mp, pt, mt, tt, v, c)
            assertEquals(answers.toString(), oracle(s(a), s(p), s(mp), pt, s(mt), tt, v), complete(answers))
            n++
        }
        assertEquals(4 * 4 * 3 * 3 * 3 * 2 * 4 * 2, n)
    }

    // ── which blocks are shown ────────────────────────────────────────────────────────────────

    @Test
    fun `place, time and vibe are shown only when neither person answered No`() {
        for (a in Attendance.entries) for (p in Attendance.entries) {
            val shown = a != Attendance.No && p != Attendance.No
            assertEquals("$a/$p", shown, ReviewAnswers(a, p).showRest)
        }
        assertTrue(ReviewAnswers().showRest)
    }

    @Test
    fun `charms show after vibe row 1 or 2 only`() {
        assertFalse(full.copy(vibe = null).showCharms)
        assertTrue(full.copy(vibe = 0).showCharms)
        assertTrue(full.copy(vibe = 1).showCharms)
        assertFalse(full.copy(vibe = 2).showCharms)
    }

    @Test
    fun `the follow-ups open under a No only`() {
        assertFalse(full.showPlaceFollowUp)
        assertTrue(full.withMetPlace(YesNo.No).showPlaceFollowUp)
        assertTrue(full.withMetTime(YesNo.No).showTimeFollowUp)
        assertFalse(full.showTimeFollowUp)
    }

    // ── reset rules ───────────────────────────────────────────────────────────────────────────

    @Test
    fun `place Yes clears the typed place and time Yes clears the typed time`() {
        val a = full.withMetPlace(YesNo.No).withPlaceText("Cafe").withMetTime(YesNo.No).withTimeText("19:35")
        val b = a.withMetPlace(YesNo.Yes)
        assertEquals("", b.placeText)
        assertEquals("19:35", b.timeText)
        val c = b.withMetTime(YesNo.Yes)
        assertEquals("", c.timeText)
    }

    @Test
    fun `typing a follow-up that is not open stores nothing`() {
        assertEquals("", full.withPlaceText("x").placeText)
        assertEquals("", full.withTimeText("19:35").timeText)
    }

    @Test
    fun `the place text is capped at the servers limit`() {
        val a = full.withMetPlace(YesNo.No).withPlaceText("a".repeat(MAX_PLACE_TEXT + 50))
        assertEquals(MAX_PLACE_TEXT, a.placeText.length)
    }

    @Test
    fun `an emoji pair straddling index 200 cuts to 199 code units`() {
        // 199 letters, then U+1F600 as its two UTF-16 units (indexes 199 and 200), then a tail.
        val typed = "a".repeat(199) + "\uD83D\uDE00" + "tail"
        val cut = typed.cutAtCodePoint(MAX_PLACE_TEXT)
        assertEquals(199, cut.length)
        assertEquals("a".repeat(199), cut)
        val viaAnswers = full.withMetPlace(YesNo.No).withPlaceText(typed).placeText
        assertEquals(199, viaAnswers.length)
        assertFalse(Character.isHighSurrogate(viaAnswers.last()))
    }

    @Test
    fun `exactly 200 code units is kept whole, a pair that fits included`() {
        val plain = "a".repeat(200)
        assertEquals(plain, plain.cutAtCodePoint(MAX_PLACE_TEXT))
        val withPair = "a".repeat(198) + "\uD83D\uDE00" // 200 units, the pair ends exactly at the limit
        assertEquals(200, withPair.length)
        assertEquals(withPair, withPair.cutAtCodePoint(MAX_PLACE_TEXT))
    }

    @Test
    fun `a lone high surrogate at index 199 is dropped`() {
        val typed = "a".repeat(199) + "\uD83D" + "b".repeat(10)
        assertEquals("a".repeat(199), typed.cutAtCodePoint(MAX_PLACE_TEXT))
    }

    @Test
    fun `an ordinary 300 character string cuts to 200`() {
        val typed = "b".repeat(300)
        assertEquals("b".repeat(200), typed.cutAtCodePoint(MAX_PLACE_TEXT))
        assertEquals(200, full.withMetPlace(YesNo.No).withPlaceText(typed).placeText.length)
    }

    @Test
    fun `vibe row 3 clears the charms and rows 1 and 2 keep them`() {
        val picked = full.withCharmToggled("spark").withCharmToggled("kind")
        assertEquals(setOf("spark", "kind"), picked.charms)
        assertEquals(setOf("spark", "kind"), picked.withVibe(1).charms)
        assertEquals(emptySet<String>(), picked.withVibe(2).charms)
        assertEquals(emptySet<String>(), picked.withVibe(2).withVibe(0).charms)
    }

    @Test
    fun `a charm toggles, and only after row 1 or 2 and only a section 51 id`() {
        assertEquals(emptySet<String>(), both.withCharmToggled("spark").charms)
        assertEquals(emptySet<String>(), full.withVibe(2).withCharmToggled("spark").charms)
        assertEquals(emptySet<String>(), full.withCharmToggled("not-a-charm").charms)
        val on = full.withCharmToggled("spark")
        assertEquals(setOf("spark"), on.charms)
        assertEquals(emptySet<String>(), on.withCharmToggled("spark").charms)
    }

    @Test
    fun `a No on either attendance question drops place, time, vibe and charms with their answers`() {
        val loaded = full.withMetPlace(YesNo.No).withPlaceText("Cafe").withMetTime(YesNo.No).withTimeText("19:35").withCharmToggled("spark")
        for (a in listOf(loaded.withSelfAttendance(Attendance.No), loaded.withPartnerAttendance(Attendance.No))) {
            assertNull(a.metPlace); assertNull(a.metTime); assertNull(a.vibe)
            assertEquals("", a.placeText); assertEquals("", a.timeText)
            assertEquals(emptySet<String>(), a.charms)
        }
    }

    @Test
    fun `answers cannot be given to a hidden block`() {
        val hidden = ReviewAnswers(Attendance.No, Attendance.OnTime)
        assertEquals(hidden, hidden.withMetPlace(YesNo.Yes).withMetTime(YesNo.Yes).withVibe(0))
    }

    @Test
    fun `changing back from No does not bring the old answers back`() {
        val a = full.withSelfAttendance(Attendance.No).withSelfAttendance(Attendance.OnTime)
        assertNull(a.metPlace); assertNull(a.vibe)
        assertFalse(complete(a))
    }

    @Test
    fun `a vibe row outside 0 to 2 is not a row`() {
        assertEquals(full, full.withVibe(3))
        assertEquals(full, full.withVibe(-1))
    }

    // ── toSubmitBody ──────────────────────────────────────────────────────────────────────────

    private fun json(a: ReviewAnswers): String =
        ApiJson.json.encodeToString(SubmitReviewDto.serializer(), toSubmitBody(a)!!)

    /** Key order is not the contract; the keys and values are. */
    private fun assertBody(expected: String, a: ReviewAnswers) =
        assertEquals(Json.parseToJsonElement(expected), Json.parseToJsonElement(json(a)))

    @Test
    fun `fixture SIMPLE from the servers e2e`() {
        // test/review.e2e-spec.ts SIMPLE: on_time, on_time, metAtPlace true, metAtTime true, vibe not_my_vibe
        val a = both.withMetPlace(YesNo.Yes).withMetTime(YesNo.Yes).withVibe(2)
        assertBody("""{"partnerAttendance":"on_time","selfAttendance":"on_time","metAtPlace":true,"metAtTime":true,"vibe":"not_my_vibe"}""", a)
    }

    @Test
    fun `fixture FULL from the servers e2e`() {
        // test/review.e2e-spec.ts FULL: typed place and time, see_again, charms spark + kind (its duplicate spark is not built)
        val a = both.withMetPlace(YesNo.No).withPlaceText("  Cafe Mitte Hinterhof ").withMetTime(YesNo.No).withTimeText("19:35")
            .withVibe(0).withCharmToggled("kind").withCharmToggled("spark")
        assertBody("""{"partnerAttendance":"on_time","selfAttendance":"on_time","metAtPlace":false,"metAtTime":false,""" +
                """"metPlaceText":"Cafe Mitte Hinterhof","metTime":"19:35","vibe":"see_again","charmIds":["spark","kind"]}""", a)
    }

    @Test
    fun `fixture a No for yourself from the servers e2e is attendance only`() {
        // test/review.e2e-spec.ts: { selfAttendance: 'no', partnerAttendance: 'on_time' }
        val a = full.withCharmToggled("spark").withSelfAttendance(Attendance.No)
        assertBody("""{"partnerAttendance":"on_time","selfAttendance":"no"}""", a)
    }

    @Test
    fun `a partner No is attendance only too`() {
        assertBody("""{"partnerAttendance":"no","selfAttendance":"late"}""", ReviewAnswers(Attendance.Late, Attendance.No),
        )
    }

    @Test
    fun `Late is sent as given and the shown questions follow`() {
        val a = ReviewAnswers(Attendance.Late, Attendance.OnTime).withMetPlace(YesNo.Yes).withMetTime(YesNo.Yes).withVibe(1)
        assertBody("""{"partnerAttendance":"on_time","selfAttendance":"late","metAtPlace":true,"metAtTime":true,"vibe":"no_spark"}""", a)
    }

    @Test
    fun `a hidden answer is never sent even if a state held one`() {
        // Built by the constructor on purpose: the builder must drop what the screen did not ask, whatever the state holds.
        val dirty = ReviewAnswers(Attendance.OnTime, Attendance.OnTime, YesNo.Yes, "typed", YesNo.Yes, "19:35", 2, setOf("spark"))
        val body = json(dirty)
        for (key in listOf("metPlaceText", "metTime\"", "charmIds")) assertFalse("$key in $body", body.contains(key))
        assertFalse(body.contains("null"))
        assertFalse(body.contains("typed"))
    }

    @Test
    fun `no body is built for an incomplete review`() {
        assertNull(toSubmitBody(both))
        assertNull(toSubmitBody(ReviewAnswers()))
    }

    @Test
    fun `an empty charm set leaves the key out`() {
        assertFalse(json(full.withVibe(0)).contains("charmIds"))
    }
}
