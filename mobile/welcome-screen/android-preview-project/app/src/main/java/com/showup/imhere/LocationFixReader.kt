/*
 * LocationFixReader.kt
 * ShowUp · one fresh position for I'm here (SHOWUP-211, R14; moved from the retired arrival check-in, SHOWUP-195)
 *
 * ONE FIX, FRESH OR NOTHING. The server measures the fix against the meeting point at 50 m, so there is no
 * last-known fallback here (unlike Find my date's): an old position would say the person was somewhere they were
 * not, and a fix older than [MAX_FIX_AGE_MS] is refused. The 10 s bound ([LOCATION_FIX_TIMEOUT_MS]) is the view
 * model's `withTimeoutOrNull`, not this class's: it covers every provider asked below, and cancelling it cancels the
 * read in flight. Permission is a precondition (the location gate blocks the Date screen); a denied or unavailable
 * fix at tap time is null, which is frame E.
 *
 * HIGH ACCURACY, AS iOS ASKS FOR `kCLLocationAccuracyBest`. Addendum 1 refuses a fix worse than
 * [ACCURACY_LIMIT_METRES] (A3), and a bare `getCurrentLocation` on API 31+ is `QUALITY_BALANCED_POWER_ACCURACY`
 * (about 100 m, often without GPS), so a person who is really at the meeting point would see E. API 31+ asks once, at
 * `QUALITY_HIGH_ACCURACY`: fused where the phone has it, else GPS, else network. API 30 has no quality to ask for, so
 * it asks network first (fast, and Wi-Fi places a cafe well indoors), then GPS when that fix is missing, stale,
 * reports no accuracy or is worse than 100 m. GPS's fresh fix stands; without one the network fix does, and the rules
 * turn it into E ([providerOrder], [pickFix]).
 *
 * Nothing here logs a coordinate, and [LocationFix.toString] must never reach a log.
 */
package com.showup.imhere

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.location.LocationRequest
import android.os.Build
import android.os.CancellationSignal
import android.os.SystemClock
import androidx.annotation.RequiresApi
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import kotlinx.coroutines.suspendCancellableCoroutine
import java.util.concurrent.Executor
import kotlin.coroutines.resume

/** A position. [accuracyM] is null when the platform reported none. */
data class LocationFix(val latitude: Double, val longitude: Double, val accuracyM: Double?)

fun interface LocationFixReader {
    /** One fresh fix, or null: no permission, services off, no provider, or no answer. */
    suspend fun fix(): LocationFix?
}

/**
 * The providers to ask, in order (see the header). API 31+: one, fused if the phone has it, else GPS, else network.
 * API 30: network then GPS, each only while switched on. Empty when nothing can answer, which is E.
 */
internal fun providerOrder(sdk: Int, hasFused: Boolean, gpsOn: Boolean, networkOn: Boolean): List<String> =
    if (sdk >= Build.VERSION_CODES.S) {
        listOfNotNull(
            when {
                hasFused -> LocationManager.FUSED_PROVIDER
                gpsOn -> LocationManager.GPS_PROVIDER
                networkOn -> LocationManager.NETWORK_PROVIDER
                else -> null
            },
        )
    } else {
        listOfNotNull(LocationManager.NETWORK_PROVIDER.takeIf { networkOn }, LocationManager.GPS_PROVIDER.takeIf { gpsOn })
    }

/** A fix worth stopping at before the last provider: it reports an accuracy, and that accuracy passes the 100 m rule. */
internal fun accurateEnough(fix: LocationFix): Boolean = fix.accuracyM != null && !tooInaccurate(fix.accuracyM)

/**
 * Asks [order] one provider at a time, [read] giving a FRESH fix or null. An earlier provider's fix ends the search
 * only when [accurateEnough]; the last provider's fresh fix stands as it is; with none, the earlier fresh fix that was
 * not good enough is the answer, so the rules show E for it rather than nothing.
 */
internal suspend fun pickFix(order: List<String>, read: suspend (String) -> LocationFix?): LocationFix? {
    var fallback: LocationFix? = null
    for ((i, provider) in order.withIndex()) {
        val fix = read(provider) ?: continue
        if (i == order.lastIndex || accurateEnough(fix)) return fix
        fallback = fix
    }
    return fallback
}

class AndroidLocationFixReader(context: Context) : LocationFixReader {

    private val app = context.applicationContext

    override suspend fun fix(): LocationFix? {
        val allowed = listOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
            .any { ContextCompat.checkSelfPermission(app, it) == PackageManager.PERMISSION_GRANTED }
        if (!allowed) return null
        val manager = app.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
        if (!LocationManagerCompat.isLocationEnabled(manager)) return null
        val order = providerOrder(
            sdk = Build.VERSION.SDK_INT,
            hasFused = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && manager.hasProvider(LocationManager.FUSED_PROVIDER),
            gpsOn = manager.isProviderEnabled(LocationManager.GPS_PROVIDER),
            networkOn = manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER),
        )
        return pickFix(order) { provider -> fresh(current(manager, provider)) }
    }

    /** A cached answer is not where the person is now: null, which is frame E (or the next provider on API 30). */
    private fun fresh(location: Location?): LocationFix? {
        if (location == null || !isFresh(location.elapsedRealtimeNanos, SystemClock.elapsedRealtimeNanos())) return null
        return LocationFix(location.latitude, location.longitude, if (location.hasAccuracy()) location.accuracy.toDouble() else null)
    }

    private suspend fun current(manager: LocationManager, provider: String): Location? =
        suspendCancellableCoroutine { cont ->
            val signal = CancellationSignal()
            cont.invokeOnCancellation { signal.cancel() }
            val executor = ContextCompat.getMainExecutor(app)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    currentHighAccuracy(manager, provider, signal, executor) { if (cont.isActive) cont.resume(it) }
                } else {
                    LocationManagerCompat.getCurrentLocation(manager, provider, signal, executor) { location ->
                        if (cont.isActive) cont.resume(location)
                    }
                }
            } catch (_: SecurityException) {
                // Access withdrawn between the check and the ask.
                if (cont.isActive) cont.resume(null)
            } catch (_: IllegalArgumentException) {
                // The provider went away between choosing it and asking it.
                if (cont.isActive) cont.resume(null)
            }
        }

    /** The API 31 overload: the only one that takes a quality, so the answer is GPS-grade wherever the phone can give it. */
    @RequiresApi(Build.VERSION_CODES.S)
    private fun currentHighAccuracy(
        manager: LocationManager,
        provider: String,
        signal: CancellationSignal,
        executor: Executor,
        answer: (Location?) -> Unit,
    ) {
        val request = LocationRequest.Builder(0).setQuality(LocationRequest.QUALITY_HIGH_ACCURACY).build()
        manager.getCurrentLocation(provider, request, signal, executor) { answer(it) }
    }
}
