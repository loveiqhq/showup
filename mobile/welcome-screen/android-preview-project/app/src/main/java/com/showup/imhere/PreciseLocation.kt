/*
 * PreciseLocation.kt
 * ShowUp · is the phone's location precise? (SHOWUP-216, Date 03 addendum 1, A2)
 *
 * With Precise location off the phone shares only an approximate position, so the server's 50 m check can never pass
 * and "Move closer" would be the wrong thing to say. I'm here asks THIS before it reads a fix or calls the server, on
 * every tap, and shows the Precise location is off sheet instead.
 *
 * ALWAYS THE REAL OS STATE. The dev demo implements the fix reader and the store but never this, so a recording can
 * switch Precise off in the system settings and see the sheet, then switch it on and see I'm here succeed.
 */
package com.showup.imhere

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.core.content.ContextCompat

fun interface PreciseLocation {
    /** Only approximate location is shared: coarse is granted and fine is not. */
    fun isApproximate(): Boolean
}

/**
 * Approximate = `ACCESS_COARSE_LOCATION` granted and `ACCESS_FINE_LOCATION` not (Android 12's "Approximate" choice).
 * No location permission at all is not approximate: the location gate owns that, and a fix at tap time is null (E).
 */
class AndroidPreciseLocation(context: Context) : PreciseLocation {
    private val app = context.applicationContext

    override fun isApproximate(): Boolean = approximateOf(
        fine = granted(Manifest.permission.ACCESS_FINE_LOCATION),
        coarse = granted(Manifest.permission.ACCESS_COARSE_LOCATION),
    )

    private fun granted(permission: String) =
        ContextCompat.checkSelfPermission(app, permission) == PackageManager.PERMISSION_GRANTED
}

/** The rule on its own, for the test. */
fun approximateOf(fine: Boolean, coarse: Boolean): Boolean = coarse && !fine

/** `Open settings`: the app's own page in the system settings, where Precise is switched on. */
fun appSettingsIntent(packageName: String): Intent =
    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
