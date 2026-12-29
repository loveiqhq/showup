/*
 * ChangeRepository.kt
 * ShowUp · what Date 05 asks the backend, and the app's own types for the answers (SHOWUP-196)
 *
 * Every call goes through the GENERATED client. Nothing here describes a URL or a request body. The
 * model is the app's own so a screen never imports a generated type: a regenerated enum constant
 * must not change what a screen reads or what the phone sends.
 *
 * NO PLACE NAME, ADDRESS, COORDINATE OR DISTANCE LEAVES THIS FILE FOR ANALYTICS. They are values for
 * the screen; the events carry ids of dates and kinds only (ticket, Data and legal).
 */
package com.showup.change

import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.api.ShowUpApi
import com.showup.api.generated.model.AgreeChangeDto
import com.showup.api.generated.model.ChangePendingDto
import com.showup.api.generated.model.ChangePlaceDto
import com.showup.api.generated.model.ChangeStateDto
import com.showup.api.generated.model.ChangeSuggestionDto
import com.showup.api.generated.model.SuggestChangeDto
import com.showup.api.outcome
import kotlinx.coroutines.CancellationException
import retrofit2.Response
import java.io.IOException
import java.time.Instant
import java.util.UUID
import com.showup.api.generated.model.ChangeEntry as WireEntry
import com.showup.api.generated.model.ChangeKind as WireKind
import com.showup.api.generated.model.ChangeStatus as WireStatus

/**
 * What was suggested. Only a time can be suggested now: [Place] is read, never sent -- a place suggestion still open when
 * places were retired (SHOWUP-221) keeps its card in the thread.
 */
enum class ChangeKind(val wire: String) {
    Time("time"),
    Place("place"),
}

/** §42 `change_entry`: where the picker was opened from. `cancel_sheet` is Date 07's guard sheet. */
enum class ChangeEntry(val wire: String) {
    CoordinateTile("coordinate_tile"),
    ChatChip("chat_chip"),
    CounterCard("counter_card"),
    CounterThread("counter_thread"),
    CancelSheet("cancel_sheet"),
    ;

    companion object {
        fun fromWire(wire: String): ChangeEntry? = entries.firstOrNull { it.wire == wire }
    }
}

/** Where `I agree` was tapped: the request card on the Date screen, or the card in the thread. */
enum class AgreeSurface(val wire: String) {
    CoordinateCard("coordinate_card"),
    Thread("thread"),
}

/** [Kept]: the receiver kept the original. [Retired]: a place suggestion still open when places were retired. */
enum class ChangeStatus { Pending, Agreed, Kept, Replaced, Expired, Retired }

/** The three kinds of public place a retired suggestion can name. */
enum class PlaceType { Cafe, Bar, Restaurant }

/** A suggested place, as the server stored it. */
data class ChangePlace(val placeId: String, val name: String, val type: PlaceType, val address: String)

/**
 * One suggestion, in every state it can be read in. [time] is set for a time, [place] for a place. The
 * `expired*` fields are the binding values AT the moment it expired, for the system line. A pending
 * item from the date payload carries no status history: [status] is Pending and the rest null.
 */
data class ChangeSuggestion(
    val id: String,
    val kind: ChangeKind,
    val byYou: Boolean,
    val time: Instant?,
    val place: ChangePlace?,
    val wasTime: Instant,
    val wasPlaceName: String?,
    val deadline: Instant,
    val createdAt: Instant,
    val status: ChangeStatus = ChangeStatus.Pending,
    val answeredAt: Instant? = null,
    val expiredAt: Instant? = null,
    val expiredBindingTime: Instant? = null,
    /** Set on a suggestion made before messaging opened and still open then: its card is the thread's first. */
    val messagingOpenedAt: Instant? = null,
)

/**
 * The `change` block of the date payload. [slots] are the server's later start times (the client never
 * computes them); [timeWas] is the ORIGINAL meet time after an agreed change, for `Changed · was {original}`.
 * Whether one can be suggested now is [com.showup.date.ActiveDate.changeAllowed].
 */
data class DateChange(
    val slots: List<Instant>,
    val timeWas: Instant?,
    val pending: List<ChangeSuggestion>,
)

/**
 * What `Suggest` sends. [clientId] is the same on every retry of one send (R14). [answersId] is the suggestion `Suggest
 * another` answers: the server refuses the counter when that one is no longer open.
 */
data class SuggestRequest(
    val time: Instant,
    val entry: ChangeEntry,
    val clientId: String,
    val tz: String,
    val answersId: String? = null,
)

/**
 * What `Suggest` came back with. [Stale] is 409: the server refuses a suggestion that can no longer be made
 * (past the cutoff, after a check-in, a slot no longer offered, the countered suggestion already answered), and asking again cannot
 * change that -- so it is not K: the picker closes and the date is read again. Everything else that is not a
 * success ([Failed]: no response, 503, any other status) is K, and a retry may succeed.
 */
sealed interface SuggestResult {
    data class Sent(val suggestion: ChangeSuggestion) : SuggestResult

    data object Stale : SuggestResult

    data class Failed(val why: CallFailure) : SuggestResult
}

/**
 * What `I agree` or `Keep the original` came back with. [Stale] is 409: it is no longer pending (replaced, expired, answered), the
 * caller's own, past its deadline, or a check-in came -- asking again cannot change that, so the surface
 * reads the date and the thread again and shows the real state, with no error. [Failed] (no response, 5xx)
 * is the red retry line.
 */
sealed interface AnswerResult {
    data class Done(val suggestion: ChangeSuggestion) : AnswerResult

    data object Stale : AnswerResult

    data class Failed(val why: CallFailure) : AnswerResult
}

/** Date 05's calls, behind an interface so the models are tested with no network. */
interface ChangeStore {
    /** A suggestion; a repeat of the same clientId is answered with the stored one. */
    suspend fun suggest(dateId: String, request: SuggestRequest): SuggestResult

    /** `I agree`: the suggestion becomes binding for both. A repeat by the receiver is answered 200 again. */
    suspend fun agree(dateId: String, suggestionId: String, surface: AgreeSurface): AnswerResult

    /** `Keep the original`, in the thread only: the suggestion closes and the binding time stays. */
    suspend fun keep(dateId: String, suggestionId: String): AnswerResult

    /** Every suggestion of the date, oldest first, all statuses: the thread's cards and system lines. */
    suspend fun suggestions(dateId: String): Outcome<List<ChangeSuggestion>>
}

class ApiChangeStore(private val api: ShowUpApi) : ChangeStore {

    /**
     * [outcome]'s line between "no response" and "a response that is not a success", plus the one answer that is
     * neither: 409, which the caller resolves with a date read rather than a retry.
     */
    override suspend fun suggest(dateId: String, request: SuggestRequest): SuggestResult = try {
        // By wire value, not constant name: a regenerated enum constant must not change what is sent.
        val body = SuggestChangeDto(
            clientId = UUID.fromString(request.clientId),
            entry = WireEntry.entries.first { it.value == request.entry.wire },
            kind = SuggestChangeDto.Kind.time,
            time = request.time.atOffset(java.time.ZoneOffset.UTC),
            answersId = request.answersId?.let(UUID::fromString),
            tz = request.tz,
        )
        val response = api.dates.suggestDateChange(dateId, body)
        val sent = response.body()
        when {
            response.isSuccessful && sent != null -> SuggestResult.Sent(sent.toSuggestion())
            response.code() == 409 -> SuggestResult.Stale
            else -> SuggestResult.Failed(CallFailure.Server)
        }
    } catch (e: CancellationException) {
        throw e
    } catch (e: IOException) {
        SuggestResult.Failed(CallFailure.Network)
    } catch (e: Exception) {
        SuggestResult.Failed(CallFailure.Server)
    }

    override suspend fun agree(dateId: String, suggestionId: String, surface: AgreeSurface): AnswerResult = answer {
        val wire = AgreeChangeDto.Surface.entries.first { it.value == surface.wire }
        api.dates.agreeDateChange(dateId, suggestionId, AgreeChangeDto(wire))
    }

    override suspend fun keep(dateId: String, suggestionId: String): AnswerResult = answer {
        api.dates.keepDateOriginal(dateId, suggestionId)
    }

    /** The two answers' one mapping: the stored suggestion, 409 (no longer open), or a failure a retry may fix. */
    private inline fun answer(call: () -> Response<ChangeSuggestionDto>): AnswerResult = try {
        val response = call()
        val stored = response.body()
        when {
            response.isSuccessful && stored != null -> AnswerResult.Done(stored.toSuggestion())
            response.code() == 409 -> AnswerResult.Stale
            else -> AnswerResult.Failed(CallFailure.Server)
        }
    } catch (e: CancellationException) {
        throw e
    } catch (e: IOException) {
        AnswerResult.Failed(CallFailure.Network)
    } catch (e: Exception) {
        AnswerResult.Failed(CallFailure.Server)
    }

    override suspend fun suggestions(dateId: String): Outcome<List<ChangeSuggestion>> = outcome {
        val response = api.dates.listDateChangeSuggestions(dateId)
        response.body()?.takeIf { response.isSuccessful }?.map { it.toSuggestion() }
    }
}

// ── the generated types, read once ──────────────────────────────────────────────────────────────

private fun ChangePlaceDto.Type.toType() = when (this) {
    ChangePlaceDto.Type.cafe -> PlaceType.Cafe
    ChangePlaceDto.Type.bar -> PlaceType.Bar
    ChangePlaceDto.Type.restaurant -> PlaceType.Restaurant
}

private fun WireKind.toKind() = if (this == WireKind.time) ChangeKind.Time else ChangeKind.Place

private fun ChangePlaceDto.toPlace() = ChangePlace(placeId, name, type.toType(), address)

private fun ChangeSuggestionDto.toSuggestion() = ChangeSuggestion(
    id = id.toString(),
    kind = kind.toKind(),
    byYou = byYou,
    time = time?.toInstant(),
    place = place?.toPlace(),
    wasTime = wasTime.toInstant(),
    wasPlaceName = wasPlace?.name,
    deadline = deadline.toInstant(),
    createdAt = createdAt.toInstant(),
    status = when (status) {
        WireStatus.pending -> ChangeStatus.Pending
        WireStatus.agreed -> ChangeStatus.Agreed
        WireStatus.kept -> ChangeStatus.Kept
        WireStatus.replaced -> ChangeStatus.Replaced
        WireStatus.expired -> ChangeStatus.Expired
        WireStatus.retired -> ChangeStatus.Retired
    },
    answeredAt = answeredAt?.toInstant(),
    expiredAt = expiredAt?.toInstant(),
    expiredBindingTime = expiredBindingTime?.toInstant(),
    messagingOpenedAt = messagingOpenedAt?.toInstant(),
)

/** A pending item of the date payload: the same shape without the status history. */
internal fun ChangePendingDto.toSuggestion() = ChangeSuggestion(
    id = id.toString(),
    kind = kind.toKind(),
    byYou = byYou,
    time = time?.toInstant(),
    place = place?.toPlace(),
    wasTime = wasTime.toInstant(),
    wasPlaceName = wasPlace?.name,
    deadline = deadline.toInstant(),
    createdAt = createdAt.toInstant(),
)

internal fun ChangeStateDto.toChange() = DateChange(
    slots = slots.map { it.toInstant() },
    timeWas = timeWas?.toInstant(),
    pending = pending.map { it.toSuggestion() },
)
