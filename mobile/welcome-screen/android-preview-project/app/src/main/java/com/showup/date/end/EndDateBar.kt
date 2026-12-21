/*
 * EndDateBar.kt
 * ShowUp · A, the End Date bar (SHOWUP-197, 213), from `DateStatusBar` in `screen-end-report-reference.jsx`
 *
 * The footer slot of the Date screen once the person's own I'm here is stored. ONE state here: the kit's "Date
 * complete · Browsing's unlocked · Rate" variant is deleted, because Search stays blocked until the review.
 *
 * SHOWUP-211 (Date 03) extended the kit's `DateStatusBar` with its K state -- `{name} is here` over End date -- so the
 * drawing now lives once, in [DateStatusBar]; this is its M state under the name Date 06 gave it, so Date 06's
 * samples, fit frames and tests keep reading it as they always have.
 */
package com.showup.date.end

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.showup.imhere.DateStatusBar

const val END_BAR_TAG = "end:bar"
const val END_BAR_TILE_TAG = "end:bar-tile"
const val END_BAR_BUTTON_TAG = "end:bar-button"

/** M: `Your date with {name}` · `Tap End date when your date is finished.` · `End date`; [endFrom] set, the locked `From {meet}`. */
@Composable
fun EndDateBar(name: String, onEnd: () -> Unit, modifier: Modifier = Modifier, endFrom: String? = null) =
    DateStatusBar(name, onEnd = onEnd, modifier = modifier, endFrom = endFrom)
