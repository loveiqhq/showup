/*
 * ReviewRepository.kt
 * ShowUp · Send review (SHOWUP-203)
 *
 * Through the GENERATED client. The server stores one review per person per date and answers a second send with the same
 * success, so a retry or a double tap is SENT here, not an error ("the client treats it as sent"). A 409 whose code says the
 * review was already sent is the same; the server does not send one today, the code is the guard for a server that does.
 * Every other refusal (`not_on_date`, `date_not_ended`, `review_not_required`, `review_variant_unsupported`, a 404) and every
 * transport failure, offline included, is a failure: nothing was stored and the person may try again.
 */
package com.showup.review

import com.showup.api.CallFailure
import com.showup.api.Outcome
import com.showup.api.ShowUpApi
import com.showup.api.generated.model.SubmitReviewDto
import com.showup.date.refusalCode
import kotlinx.coroutines.CancellationException
import java.io.IOException

/** The 409 codes that mean "this person's review is already stored". */
internal val ALREADY_SENT_CODES = setOf("review_already_sent", "already_reviewed")

interface ReviewRepository {
    suspend fun submit(dateId: String, body: SubmitReviewDto): Outcome<Unit>
}

class ApiReviewRepository(private val api: ShowUpApi) : ReviewRepository {

    override suspend fun submit(dateId: String, body: SubmitReviewDto): Outcome<Unit> = try {
        val response = api.dates.submitReview(dateId, body)
        when {
            response.isSuccessful -> Outcome.Ok(Unit)
            response.code() == 409 && refusalCode(response) in ALREADY_SENT_CODES -> Outcome.Ok(Unit)
            else -> Outcome.Failed(CallFailure.Server)
        }
    } catch (e: CancellationException) {
        throw e
    } catch (e: IOException) {
        Outcome.Failed(CallFailure.Network)
    } catch (e: Exception) {
        Outcome.Failed(CallFailure.Server)
    }
}
