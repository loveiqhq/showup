/*
 * ReviewRoute.kt
 * ShowUp · the host of Review 01: binds the model to the screen and owns what the screen must not (SHOWUP-203)
 *
 * THE MOUNT EVENTS. `onShown` fires once per mount (the model holds the flag): a rotation keeps the model and refires
 * nothing, a kill loses it and a reopen fires again. [ReviewViewModel.resetShown] runs only when the route is genuinely
 * left, never for a configuration change, so a rotation does not count as leaving.
 *
 * THE SEND LANDS ONCE. The model's `onSent` seam is set here for the prompt route, and a `LaunchedEffect` on `sent` is the
 * net under it for a reply that arrived while the composition was being rebuilt; [onSent] is the host's, which guards
 * once per date.
 */
package com.showup.review

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.showup.profile.ProfileScreen

private tailrec fun Context.activity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.activity()
    else -> null
}

@Composable
fun ReviewRoute(
    vm: ReviewViewModel,
    subject: ReviewSubject,
    referrer: ProfileScreen?,
    onSent: () -> Unit,
    onSettings: () -> Unit,
    modifier: Modifier = Modifier,
    /** Whether the composition is going away for a configuration change (a rotation). The tests inject it. */
    changingConfigurations: () -> Boolean = { false },
) {
    val ui by vm.ui.collectAsStateWithLifecycle()
    val landing by rememberUpdatedState(onSent)
    val activity = LocalContext.current.activity()
    val rotating by rememberUpdatedState(changingConfigurations)

    LaunchedEffect(subject.dateId, subject.accountId) {
        vm.load(subject)
        vm.onShown(referrer)
    }
    DisposableEffect(vm) {
        vm.onSent = { landing() }
        onDispose {
            vm.clearOnSent()
            // A rotation disposes the composition too; only a route that is really left may count as a new mount next time.
            if (activity?.isChangingConfigurations != true && !rotating()) vm.resetShown()
        }
    }
    LaunchedEffect(ui.sent) { if (ui.sent) landing() }

    ScreenRating(
        ui = ui,
        name = subject.name,
        place = subject.place,
        time = subject.time,
        onSelfAttendance = vm::selfAttendance,
        onPartnerAttendance = vm::partnerAttendance,
        onMetPlace = vm::metPlace,
        onPlaceText = vm::placeText,
        onMetTime = vm::metTime,
        onTimeText = vm::timeText,
        onVibe = vm::vibe,
        onCharm = vm::toggleCharm,
        onSend = vm::send,
        onSettings = onSettings,
        modifier = modifier,
    )
}
