/*
 * ImHereRepository.kt
 * ShowUp · what I'm here asks the backend, and the 5 s re-read (SHOWUP-211, R6, D1)
 *
 * Every call goes through the GENERATED client: `tapImHere`, `getImHereCode`, `scanImHereCode`,
 * `confirmPartnerImHere`. Nothing here describes a URL or a request body. The four answer the caller's own `imHere`
 * block (never a method, a distance or an id); a refusal is a 409 whose body `code` says why.
 *
 * THE FIX GOES TO THE SERVER AND NOWHERE ELSE. The location is put in the request body here and is never logged,
 * reported or kept; the server measures it and stores nothing when it is too far.
 */
package com.showup.imhere

import com.showup.api.CallFailure
import com.showup.api.ShowUpApi
import com.showup.api.generated.model.CreateImHereDto
import com.showup.api.generated.model.ImHereDto
import com.showup.api.generated.model.ImHereScanDto
import com.showup.date.refusalCode
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import retrofit2.Response
import java.io.IOException
import java.math.BigDecimal
import java.time.Instant
import java.time.OffsetDateTime
import java.time.ZoneOffset
import java.util.UUID
import com.showup.api.generated.model.ImHereEntry as WireEntry

/** Why the server stored nothing (each a 409 `code`, R6). [Unknown] is a code this app does not know yet. */
enum class ImHereRefusal(val wire: String) {
    /** The server's clock (or the trusted tap time) is outside meet − 10 … meet + 30, or a scan before meet − 10. */
    OutsideWindow("outside_window"),

    /** More than 50 m from the meeting point. The answer never says how far. */
    TooFar("too_far"),

    /** The fix's reported accuracy is worse than 100 m: nothing is stored (Date 03 addendum 1, A3). The app shows E. */
    Inaccurate("inaccurate"),

    /** The date is over, cancelled, or not the viewer's. */
    NotActive("not_active"),

    /** Not the other person's valid code for this date (malformed, forged, expired, your own, another date's). */
    BadCode("bad_code"),

    /** "{name} is here" before your own I'm here. */
    NotYetHere("not_yet_here"),

    Unknown("unknown");

    companion object {
        fun fromWire(code: String?): ImHereRefusal = entries.firstOrNull { it.wire == code } ?: Unknown
    }
}

/** What a tap, a scan or a confirm came back with. */
sealed interface ImHereResult {
    /** The caller's block after the call: stored now, or already stored before it (a resend answers the same). */
    data class Stored(val imHere: ImHere) : ImHereResult

    data class Refused(val refusal: ImHereRefusal) : ImHereResult

    /** No answer ([CallFailure.Network]) or one that is not a success: nothing is known to be stored. */
    data class Failed(val why: CallFailure) : ImHereResult
}

/** What asking for the viewer's own code came back with. */
sealed interface CodeResult {
    /** The signed token to draw as a QR (71 characters), valid for the other person until [expiresAt]. */
    data class Issued(val code: String, val expiresAt: Instant) : CodeResult

    data class Refused(val refusal: ImHereRefusal) : CodeResult

    data class Failed(val why: CallFailure) : CodeResult
}

/** I'm here's calls, behind an interface so the view model is tested with no network. */
interface ImHereStore {
    /**
     * The I'm here tap: the fix, where it started, the phone's clock and the tap's id. A resend under the same
     * [clientId] (Try again after F) is answered with the stored state, as is any tap once the viewer is stored.
     */
    suspend fun tap(dateId: String, fix: LocationFix, entry: ImHereEntry, clientTime: Instant, clientId: String): ImHereResult

    /** The viewer's own signed code, for H, I and L. */
    suspend fun code(dateId: String): CodeResult

    /** The other person's code exactly as read. */
    suspend fun scan(dateId: String, code: String): ImHereResult

    /** "Yes, {name} is here": the viewer confirms the other person. No undo. */
    suspend fun confirmPartner(dateId: String): ImHereResult
}

class ApiImHereStore(private val api: ShowUpApi) : ImHereStore {

    override suspend fun tap(
        dateId: String,
        fix: LocationFix,
        entry: ImHereEntry,
        clientTime: Instant,
        clientId: String,
    ): ImHereResult = answered(badRequest = ImHereResult.Failed(CallFailure.Server)) {
        // By wire value, not constant name: a regenerated enum constant must not change what is sent.
        val dto = CreateImHereDto(
            clientId = UUID.fromString(clientId),
            clientTime = OffsetDateTime.ofInstant(clientTime, ZoneOffset.UTC),
            entry = WireEntry.entries.first { it.value == entry.wire },
            latitude = BigDecimal.valueOf(fix.latitude),
            longitude = BigDecimal.valueOf(fix.longitude),
            accuracyM = fix.accuracyM?.let(BigDecimal::valueOf),
        )
        api.dates.tapImHere(dateId, dto)
    }

    override suspend fun code(dateId: String): CodeResult = try {
        val response = api.dates.getImHereCode(dateId)
        val body = response.body()
        when {
            response.isSuccessful && body != null -> CodeResult.Issued(body.code, body.expiresAt.toInstant())
            else -> refusalOf(response)?.let { CodeResult.Refused(it) } ?: CodeResult.Failed(CallFailure.Server)
        }
    } catch (e: CancellationException) {
        throw e
    } catch (e: IOException) {
        CodeResult.Failed(CallFailure.Network)
    } catch (e: Exception) {
        CodeResult.Failed(CallFailure.Server)
    }

    // A 400 on a scan can only be the code itself (its one field, e.g. longer than the server reads): a bad code.
    override suspend fun scan(dateId: String, code: String): ImHereResult =
        answered(badRequest = ImHereResult.Refused(ImHereRefusal.BadCode)) {
            api.dates.scanImHereCode(dateId, ImHereScanDto(code = code))
        }

    override suspend fun confirmPartner(dateId: String): ImHereResult =
        answered(badRequest = ImHereResult.Failed(CallFailure.Server)) { api.dates.confirmPartnerImHere(dateId) }

    /**
     * A success is the block; 409 is its refusal code; 403 / 404 is [ImHereRefusal.NotActive] (the date is not, or no
     * longer, the viewer's, and a re-read says what it is); 400 is [badRequest]; anything else a server failure and no
     * answer a network one. Cancellation is rethrown: a screen whose scope ended has not had a call fail.
     */
    private inline fun answered(badRequest: ImHereResult, call: () -> Response<ImHereDto>): ImHereResult = try {
        val response = call()
        val body = response.body()
        when {
            response.isSuccessful && body != null -> ImHereResult.Stored(body.toImHere())
            response.code() == 400 -> badRequest
            else -> refusalOf(response)?.let { ImHereResult.Refused(it) } ?: ImHereResult.Failed(CallFailure.Server)
        }
    } catch (e: CancellationException) {
        throw e
    } catch (e: IOException) {
        ImHereResult.Failed(CallFailure.Network)
    } catch (e: Exception) {
        ImHereResult.Failed(CallFailure.Server)
    }

    private fun refusalOf(response: Response<*>): ImHereRefusal? = when (response.code()) {
        409 -> ImHereRefusal.fromWire(refusalCode(response))
        403, 404 -> ImHereRefusal.NotActive
        else -> null
    }
}

/** The payload's block in the app's own types; the Date screen's read and every I'm here answer go through it. */
internal fun ImHereDto.toImHere(): ImHere = ImHere(
    state = ImHereState.fromWire(state.value),
    met = met,
    window = ImHereWindow.fromWire(window.value) ?: ImHereWindow.Before,
    opensAt = opensAt.toInstant(),
    closesAt = closesAt.toInstant(),
    partnerHere = partnerHere,
    partnerHereAt = partnerHereAt?.toInstant(),
    iceBreakerId = iceBreakerId,
)

/**
 * The 5 s re-read (D1, "at once" = push plus a short refresh loop): while the Date screen or one of its I'm here
 * overlays is open, [tick] runs every [periodMs], so the other person's I'm here, scan or confirm reaches this phone
 * within seconds even when the push does not. A ticker rather than a timer: it runs in the scope it is given, so a
 * test drives it with virtual time and a screen's scope cancels it. [start] twice is one loop.
 */
class RefreshTicker(
    private val periodMs: Long = IM_HERE_REFRESH_MS,
    private val tick: suspend () -> Unit,
) {
    private var job: Job? = null

    val running: Boolean get() = job?.isActive == true

    fun start(scope: CoroutineScope) {
        if (running) return
        job = scope.launch {
            while (isActive) {
                delay(periodMs)
                tick()
            }
        }
    }

    fun stop() {
        job?.cancel()
        job = null
    }
}
