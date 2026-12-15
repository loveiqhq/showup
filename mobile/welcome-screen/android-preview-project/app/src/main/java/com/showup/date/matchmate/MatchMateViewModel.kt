/*
 * MatchMateViewModel.kt
 * ShowUp · the Match Mate card's owner, one per date (SHOWUP-201, R3 / R5 / R6)
 *
 * Loads the list, keeps the per-person deck on the phone, and reports `ice_breaker_next_tapped` once per
 * Next card. NO list (failed or empty) is no card: `question` stays null and nothing retries until the
 * Date screen asks again with [load]. Never reports `screen_viewed`, `match_mate_tab_opened` or
 * `match_mate_item_used`: the card is not a screen and has no tabs.
 */
package com.showup.date.matchmate

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.showup.analytics.AnalyticsTracker
import com.showup.api.Outcome
import com.showup.date.DateAnalytics
import com.showup.profile.report
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlin.random.Random

/** What the card draws: the question, or null for no card at all. */
data class MatchMateUi(val question: String? = null)

class MatchMateViewModel(
    private val store: IceBreakerStore,
    private val ledger: DeckLedger,
    private val analytics: AnalyticsTracker? = null,
    private val clock: ShownClock,
    private val random: Random = Random.Default,
) : ViewModel() {

    private val _state = MutableStateFlow(MatchMateUi())
    val state: StateFlow<MatchMateUi> = _state.asStateFlow()

    private var list: List<IceBreaker> = emptyList()
    private var deck: Deck? = null
    private var dateId: String? = null

    /**
     * Dates this model was told are over. A load for one is refused, so the model is right even when a caller's
     * guard is wrong: a date that ended stays held until its outcome is seen, and nothing may re-make its deck.
     */
    private val gone = mutableSetOf<String>()
    private var loading: Job? = null
    private var foreground = true

    /** The Date screen is up for [dateId]: ask for the list unless a question already shows. */
    fun load(dateId: String) {
        if (dateId in gone) return
        // A deck of another date is stale whatever happens next; one slot, swept on every read.
        ledger.load()?.takeIf { it.dateId != dateId }?.let { ledger.clear() }
        if (this.dateId == dateId && _state.value.question != null) return
        if (loading?.isActive == true) return
        this.dateId = dateId
        loading = viewModelScope.launch {
            when (val result = store.list()) {
                is Outcome.Failed -> show(null)
                is Outcome.Ok -> {
                    list = result.value
                    if (list.isEmpty()) {
                        show(null)
                    } else {
                        val d = deckFor(ledger.load(), list.map { it.id }, dateId, random)
                        ledger.save(d)
                        deck = d
                        clock.start()
                        if (!foreground) clock.pause()
                        show(current(d, list)?.text)
                    }
                }
            }
        }
    }

    /** Next card: reports the question LEFT and the foreground seconds it was shown, then advances. */
    fun next() {
        val d = deck ?: return
        val id = dateId ?: return
        val left = current(d, list) ?: return
        analytics?.report(DateAnalytics.iceBreakerNextTapped(id, left.id, clock.elapsedWholeSeconds()))
        val advanced = next(d, list.map { it.id }, random)
        ledger.save(advanced)
        deck = advanced
        clock.restart()
        show(current(advanced, list)?.text)
    }

    /**
     * Date 03's Q (SHOWUP-211): the text of question [id] in the list this model holds -- the cached `GET /ice-breakers`,
     * one list for both stories. Null with no list or an id it does not have: Q then shows without its card, as this
     * card is not drawn with no list.
     */
    fun iceBreakerText(id: String?): String? = id?.let { wanted -> list.firstOrNull { it.id == wanted }?.text }

    /** The app left or came back to the front: the clock follows. */
    fun onForeground(inFront: Boolean) {
        foreground = inFront
        if (inFront) clock.resume() else clock.pause()
    }

    /**
     * The date ended, was cancelled, or another one is held now: the kept deck goes, and the card with it.
     *
     * The ledger is one slot shared by every model, so this clears it only when it still holds THIS date's deck.
     * What keeps this from wiping the next date's deck: the host tells the old model only when the held date
     * changes, and the new model's save comes after a network fetch. It is not order-proof: a model that knows no
     * date (never loaded, or already told) clears whatever is there.
     */
    fun dateGone() {
        loading?.cancel()
        val id = dateId
        if (id != null) gone += id
        if (id == null || ledger.load()?.dateId == id) ledger.clear()
        list = emptyList()
        deck = null
        dateId = null
        show(null)
    }

    private fun show(question: String?) {
        _state.value = MatchMateUi(question)
    }
}
