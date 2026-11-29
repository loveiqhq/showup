/*
 * IceBreakerDeck.kt
 * ShowUp · the order a person sees the ice-breaker questions in (SHOWUP-201, R3)
 *
 * Pure: the random source is passed in, so a test pins the order and the app gives every phone its own.
 * The reference (`screen-match-mate-reference.jsx`, `useIceBreakerDeck`) is the rule: shuffled per
 * person, kept per date, reshuffled after the last with the question just shown never first.
 */
package com.showup.date.matchmate

import kotlin.random.Random

/** One date's order: the question ids, and which of them is on screen. */
data class Deck(val dateId: String, val order: List<String>, val pos: Int)

/** [ids] in a random order; [avoidFirst] is moved off the front, so a new round never opens on the card just shown. */
fun shuffle(ids: List<String>, avoidFirst: String?, random: Random): List<String> {
    val a = ids.toMutableList()
    for (i in a.size - 1 downTo 1) {
        val j = random.nextInt(i + 1)
        val t = a[i]; a[i] = a[j]; a[j] = t
    }
    if (a.size > 1 && a[0] == avoidFirst) { val t = a[0]; a[0] = a[1]; a[1] = t }
    return a
}

/**
 * The deck to use: [saved] when it is this date's and holds exactly [ids] (the server's list can change
 * between visits: a retired or added question), otherwise a fresh shuffle from the top.
 */
fun deckFor(saved: Deck?, ids: List<String>, dateId: String, random: Random): Deck {
    if (saved != null && saved.dateId == dateId &&
        saved.order.size == ids.size && saved.order.toSet() == ids.toSet() &&
        saved.pos in saved.order.indices
    ) return saved
    return Deck(dateId, shuffle(ids, null, random), 0)
}

/** One card on; after the last, a new round that does not open on the question just shown. */
fun next(deck: Deck, ids: List<String>, random: Random): Deck =
    if (deck.pos + 1 < deck.order.size) deck.copy(pos = deck.pos + 1)
    else Deck(deck.dateId, shuffle(ids, deck.order.getOrNull(deck.pos), random), 0)

/** The question on screen, or null when its id is not in [list]. */
fun current(deck: Deck, list: List<IceBreaker>): IceBreaker? {
    val id = deck.order.getOrNull(deck.pos) ?: return null
    return list.firstOrNull { it.id == id }
}
