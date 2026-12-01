/*
 * IceBreakerDeckTest.kt
 * ShowUp · the per-person ice-breaker order (SHOWUP-201, R3)
 */
package com.showup.date.matchmate

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import kotlin.random.Random

class IceBreakerDeckTest {
    private val ids = MatchMateSamples.ALL.map { it.id }

    @Test
    fun `shuffle is a permutation of the ids`() {
        repeat(20) { seed ->
            assertEquals(ids.sorted(), shuffle(ids, null, Random(seed)).sorted())
        }
    }

    @Test
    fun `avoidFirst is never first when there is more than one question`() {
        repeat(200) { seed ->
            val avoid = ids[seed % ids.size]
            assertNotEquals(avoid, shuffle(ids, avoid, Random(seed)).first())
        }
        // The smallest list that can fail: with two ids and one to avoid, the other must lead.
        repeat(50) { seed -> assertEquals("b", shuffle(listOf("a", "b"), "a", Random(seed)).first()) }
    }

    @Test
    fun `a list of one is unchanged`() {
        assertEquals(listOf("a"), shuffle(listOf("a"), "a", Random(1)))
        assertEquals(listOf("a"), shuffle(listOf("a"), null, Random(1)))
    }

    @Test
    fun `a saved deck for the same date and the same ids is kept`() {
        val saved = Deck("d1", ids.reversed(), 7)
        assertEquals(saved, deckFor(saved, ids, "d1", Random(1)))
    }

    @Test
    fun `a saved deck is reshuffled for another date, an added id or a removed id`() {
        val saved = Deck("d1", ids.reversed(), 7)
        val other = deckFor(saved, ids, "d2", Random(1))
        assertEquals("d2", other.dateId); assertEquals(0, other.pos); assertEquals(ids.sorted(), other.order.sorted())
        assertNotEquals(saved.order, other.order)

        val added = deckFor(saved, ids + "ib_new", "d1", Random(1))
        assertEquals(0, added.pos); assertEquals((ids + "ib_new").sorted(), added.order.sorted())

        val removed = deckFor(saved, ids.drop(1), "d1", Random(1))
        assertEquals(0, removed.pos); assertEquals(ids.drop(1).sorted(), removed.order.sorted())
    }

    @Test
    fun `no saved deck gives a fresh shuffle at position zero`() {
        val deck = deckFor(null, ids, "d1", Random(3))
        assertEquals(Deck("d1", shuffle(ids, null, Random(3)), 0), deck)
    }

    @Test
    fun `next advances by one, then reshuffles after the last with the one just shown not first`() {
        val random = Random(5)
        var deck = deckFor(null, listOf("a", "b", "c"), "d1", random)
        val first = deck.order
        deck = next(deck, listOf("a", "b", "c"), random); assertEquals(Deck("d1", first, 1), deck)
        deck = next(deck, listOf("a", "b", "c"), random); assertEquals(Deck("d1", first, 2), deck)
        val last = first[2]
        deck = next(deck, listOf("a", "b", "c"), random)
        assertEquals(0, deck.pos)
        assertEquals(listOf("a", "b", "c"), deck.order.sorted())
        assertNotEquals(last, deck.order.first())
    }

    @Test
    fun `three rounds of the 40 are each a permutation`() {
        val random = Random(11)
        var deck = deckFor(null, ids, "d1", random)
        repeat(3) {
            val round = mutableListOf<String>()
            repeat(ids.size) {
                round += deck.order[deck.pos]
                deck = next(deck, ids, random)
            }
            assertEquals(ids.sorted(), round.sorted())
        }
    }

    @Test
    fun `two seeds give two orders, so two phones differ`() {
        assertNotEquals(deckFor(null, ids, "d1", Random(1)).order, deckFor(null, ids, "d1", Random(2)).order)
    }

    @Test
    fun `current is the question at the position, and null when it is not in the list`() {
        val deck = Deck("d1", listOf("ib_003", "ib_001"), 1)
        assertEquals("ib_001", current(deck, MatchMateSamples.ALL)?.id)
        assertNull(current(Deck("d1", listOf("gone"), 0), MatchMateSamples.ALL))
        assertNotNull(current(deck, MatchMateSamples.ALL))
    }
}
