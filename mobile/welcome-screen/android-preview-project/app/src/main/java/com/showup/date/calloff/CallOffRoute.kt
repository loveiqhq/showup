/*
 * CallOffRoute.kt
 * ShowUp · J / K and L as destinations (SHOWUP-215): one view per showing, back consumed, one way out
 */
package com.showup.date.calloff

import androidx.activity.compose.BackHandler
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.navigation.NavController
import com.showup.AppRoute

/** One value per process, as [com.showup.date.partnerend.PartnerEndedRoute]'s: tells a rotation from a restore after process death. */
internal var callOffProcessId: String = java.util.UUID.randomUUID().toString()

@Composable
private fun ReportOncePerShowing(onShown: () -> Unit) {
    var reportedBy by rememberSaveable { mutableStateOf<String?>(null) }
    LaunchedEffect(Unit) {
        if (reportedBy != callOffProcessId) {
            reportedBy = callOffProcessId
            onShown()
        }
    }
}

/**
 * J or K. The chat is closed, so back does what the CTA does ([onLeave]: wait for any Match again tap on its way, mark the outcome
 * seen, which locks the answer, open Search). The toggle is free until then, and [model] sends every tap.
 */
@Composable
fun CalledOffRoute(
    name: String,
    photoUrl: String?,
    youWereHere: Boolean,
    model: MatchAgainModel,
    onShown: () -> Unit,
    onLeave: () -> Unit,
) {
    ReportOncePerShowing(onShown)
    BackHandler(enabled = true, onBack = onLeave)
    CalledOffTogetherScreen(name, photoUrl, youWereHere, model.answer, onMatchAgain = model::tap, onFindNext = onLeave)
}

/** L: one button, and back does what it does. [meet] is the agreed meet time already on the phone's clock. */
@Composable
fun CallOffExpiredRoute(name: String, photoUrl: String?, meet: String, onShown: () -> Unit, onFindNext: () -> Unit) {
    ReportOncePerShowing(onShown)
    BackHandler(enabled = true, onBack = onFindNext)
    CallOffExpiredScreen(name, photoUrl, meet, onFindNext)
}

/** Over whatever is up, with only the flow under it: the chat leaves the stack, so back can never reopen it. */
fun NavController.showCalledOff(route: AppRoute.CalledOff) {
    navigate(route) {
        popUpTo(AppRoute.Flow) { inclusive = false }
        launchSingleTop = true
    }
}

fun NavController.showCallOffExpired(route: AppRoute.CallOffExpired) {
    navigate(route) {
        popUpTo(AppRoute.Flow) { inclusive = false }
        launchSingleTop = true
    }
}
