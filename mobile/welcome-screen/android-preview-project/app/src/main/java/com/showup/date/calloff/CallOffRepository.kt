/*
 * CallOffRepository.kt
 * ShowUp · Call it off together: ask, answer and Match again (SHOWUP-215)
 *
 * Every call goes through the GENERATED client. A 409 means the server holds a different state than the screen drew; the
 * code is handed on as a string and the host re-reads the date and shows what it says now.
 */
package com.showup.date.calloff

import com.showup.api.CallFailure
import com.showup.api.ShowUpApi
import com.showup.api.generated.model.CallOffAnswer
import com.showup.api.generated.model.CallOffAnswerDto
import com.showup.api.generated.model.CallOffAnswerEntry
import com.showup.api.generated.model.DateCallOffDto
import com.showup.api.generated.model.MatchAgainAnswer
import com.showup.api.generated.model.MatchAgainDto
import com.showup.date.CallOff
import com.showup.date.CallOffStatus
import com.showup.date.EndedOutcome
import com.showup.date.MatchAnswer
import com.showup.date.refusalCode
import com.showup.date.toOutcome
import kotlinx.coroutines.CancellationException
import retrofit2.Response
import java.io.IOException

/** Where an answer was given (registry `calloff_answered.entry`): the chat's card or the Date screen's. */
enum class AnswerEntry(val wire: String) { Chat("chat"), DateScreen("date_screen") }

enum class CallOffAnswerKind(val wire: String) { Agree("agree"), Keep("keep") }

sealed interface CallOffResult {
    /** The request exists now (asked) or is `kept` (answered Keep). */
    data class Request(val callOff: CallOff) : CallOffResult

    /** Agree: the date ended, the outcome is J or K. */
    data class Ended(val outcome: EndedOutcome) : CallOffResult

    /** Any 409 (or a switched-off 404): the server holds another state. */
    data class Refused(val code: String) : CallOffResult

    data class Failed(val why: CallFailure) : CallOffResult
}

interface CallOffStore {
    suspend fun request(dateId: String): CallOffResult
    suspend fun answer(dateId: String, answer: CallOffAnswerKind, entry: AnswerEntry): CallOffResult

    /** true when saved; false when the server refused or the call failed (the toggle then keeps its old state). */
    suspend fun matchAgain(dateId: String, answer: MatchAnswer): Boolean
}

internal fun DateCallOffDto.toCallOff(): CallOff = CallOff(
    sentAt = sentAt.toInstant(),
    deadline = deadline.toInstant(),
    requestedByYou = requestedByYou,
    status = if (status.value == "kept") CallOffStatus.Kept else CallOffStatus.Open,
    answeredAt = answeredAt?.toInstant(),
)

class ApiCallOffStore(private val api: ShowUpApi) : CallOffStore {

    private inline fun guard(block: () -> CallOffResult): CallOffResult = try {
        block()
    } catch (e: CancellationException) {
        throw e
    } catch (e: IOException) {
        CallOffResult.Failed(CallFailure.Network)
    } catch (e: Exception) {
        CallOffResult.Failed(CallFailure.Server)
    }

    private fun <T> Response<T>.refusal(): CallOffResult? =
        if (code() == 409 || code() == 404) CallOffResult.Refused(refusalCode(this)) else null

    override suspend fun request(dateId: String): CallOffResult = guard {
        val r = api.dates.requestDateCallOff(dateId)
        val body = r.body()
        when {
            r.isSuccessful && body != null -> CallOffResult.Request(body.toCallOff())
            else -> r.refusal() ?: CallOffResult.Failed(CallFailure.Server)
        }
    }

    override suspend fun answer(dateId: String, answer: CallOffAnswerKind, entry: AnswerEntry): CallOffResult =
        guard {
            // By wire value: a regenerated constant name must not change what is sent.
            val dto = CallOffAnswerDto(
                answer = CallOffAnswer.entries.first { it.value == answer.wire },
                entry = CallOffAnswerEntry.entries.first { it.value == entry.wire },
            )
            val r = api.dates.answerDateCallOff(dateId, dto)
            val body = r.body()
            when {
                r.isSuccessful && body?.ended != null -> CallOffResult.Ended(body.ended!!.toOutcome(api))
                r.isSuccessful && body?.callOff != null -> CallOffResult.Request(body.callOff!!.toCallOff())
                else -> r.refusal() ?: CallOffResult.Failed(CallFailure.Server)
            }
        }

    override suspend fun matchAgain(dateId: String, answer: MatchAnswer): Boolean = try {
        api.dates.answerMatchAgain(dateId, MatchAgainDto(MatchAgainAnswer.entries.first { it.value == answer.wire })).isSuccessful
    } catch (e: CancellationException) {
        throw e
    } catch (e: Exception) {
        false
    }
}
