/*
 * MatchAgainModel.kt
 * ShowUp · J and K's Match again toggle (SHOWUP-215): iOS's `MatchAgainModel`
 *
 * Yes and No are a toggle until the person leaves the screen: EVERY tap is sent (the server upserts it), one at a time and in
 * order, the screen shows the tap at once, and the answer locks when the outcome is marked seen -- leaving the screen -- after which a
 * tap is refused (`match_again_closed`). A failed tap puts back the last answer the server holds, unless a later tap has replaced
 * it. [settle] waits for the taps still on their way: leaving calls it first, so the lock never overtakes an answer. Nothing is
 * ever read of the other person's answer.
 *
 * The scope is the host's, not the screen's: a tap made just before leaving still lands.
 */
package com.showup.date.calloff

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import com.showup.date.MatchAnswer
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

class MatchAgainModel(
    private val dateId: String,
    initial: MatchAnswer?,
    private val store: CallOffStore,
    private val scope: CoroutineScope,
    /** Called with each answer the SERVER now holds (not a tap still on its way, not a failed one), for a holder to keep across a recreation. */
    private val onStored: (MatchAnswer) -> Unit = {},
) {
    /** What the card shows: the person's own answer, from the outcome and then each tap. */
    var answer: MatchAnswer? by mutableStateOf(initial)
        private set

    /** The last answer the server holds, for a failed tap to go back to. */
    private var stored: MatchAnswer? = initial
    private var latest = 0
    private val order = Mutex()
    private var last: Job? = null

    fun tap(choice: MatchAnswer) {
        val mine = ++latest
        answer = choice
        last = scope.launch {
            // The mutex is fair: taps are sent in the order they were made.
            val saved = order.withLock { store.matchAgain(dateId, choice) }
            if (saved) { stored = choice; onStored(choice) } else if (mine == latest) answer = stored
        }
    }

    /** Returns once every tap made so far has been answered. */
    suspend fun settle() {
        last?.join()
    }
}

/**
 * The model for one outcome screen. The saved answer is the one the server holds (seeded from the route once, then every tap that landed; a failed tap is never saved), so a
 * recreation (font scale, dark mode, locale, process death) rebuilds the model with the person's last tap, not the route's.
 */
@Composable
fun rememberMatchAgain(dateId: String, routeAnswer: String?, store: CallOffStore, scope: CoroutineScope): MatchAgainModel {
    var saved by rememberSaveable(dateId) { mutableStateOf(routeAnswer) }
    return remember(dateId) { MatchAgainModel(dateId, MatchAnswer.fromWire(saved), store, scope, onStored = { saved = it.wire }) }
}
