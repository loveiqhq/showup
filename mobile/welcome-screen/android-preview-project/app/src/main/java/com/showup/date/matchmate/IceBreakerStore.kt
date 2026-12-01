/*
 * IceBreakerStore.kt
 * ShowUp · where the ice-breaker questions come from (SHOWUP-201)
 *
 * Through the GENERATED client, in the shape of `DateRepository.active()`. The server already returns
 * the viewer's language, English where there is no translation.
 */
package com.showup.date.matchmate

import com.showup.api.Outcome
import com.showup.api.ShowUpApi
import com.showup.api.outcome

/** A question and its stable id. The text is shown exactly as stored. */
data class IceBreaker(val id: String, val text: String)

interface IceBreakerStore {
    suspend fun list(): Outcome<List<IceBreaker>>
}

class ApiIceBreakerStore(private val api: ShowUpApi) : IceBreakerStore {
    override suspend fun list(): Outcome<List<IceBreaker>> = outcome {
        val response = api.dates.listIceBreakers()
        response.body()?.takeIf { response.isSuccessful }?.items?.map { IceBreaker(it.id, it.text) }
    }
}
