/*
 * DeleteAccount.kt
 * ShowUp · asking the server to delete this account, and the alert when a date is still on (Date 12, SHOWUP-219)
 *
 * The server refuses while a date is on: deleting would be a free way out of it. The refusal is the platform's standard
 * alert, not a Show Up sheet (the ticket's words). Settings has no Delete account row yet (its own story); it calls
 * [requestAccountDeletion] and shows [DateStillOnAlert]. Until then the developer menu is the only caller.
 */
package com.showup.account

import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.tooling.preview.Preview
import com.showup.api.Outcome
import com.showup.api.ShowUpApi
import com.showup.api.outcome
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

sealed interface DeletionAnswer {
    data object Requested : DeletionAnswer

    /** 409 `date_active`: [name] is the other person's first name, for the alert. */
    data class DateStillOn(val name: String) : DeletionAnswer
}

/** `POST /account/delete-request`. A refusal reports nothing: only a real deletion has an event. */
suspend fun requestAccountDeletion(api: ShowUpApi): Outcome<DeletionAnswer> = outcome {
    val response = api.account.requestAccountDeletion()
    when {
        response.isSuccessful -> DeletionAnswer.Requested
        response.code() == 409 -> partnerNameOf(response.errorBody()?.string())?.let(DeletionAnswer::DateStillOn)
        else -> null
    }
}

/** The refusal's `name`, or null when the 409 is some other conflict. */
private fun partnerNameOf(body: String?): String? = runCatching {
    val root = Json.parseToJsonElement(body.orEmpty()).jsonObject
    root["name"]?.jsonPrimitive?.contentOrNull?.takeIf { root["code"]?.jsonPrimitive?.contentOrNull == "date_active" }
}.getOrNull()

object DateStillOnCopy {
    const val TITLE = "Your date is still on"
    fun body(name: String) = "You can delete your account once your date with $name has ended."
    const val OK = "OK"
}

@Composable
fun DateStillOnAlert(name: String, onDismiss: () -> Unit) = AlertDialog(
    onDismissRequest = onDismiss,
    title = { Text(DateStillOnCopy.TITLE) },
    text = { Text(DateStillOnCopy.body(name)) },
    confirmButton = { TextButton(onDismiss) { Text(DateStillOnCopy.OK) } },
)

@Preview(name = "Date 12 · delete refused · 320", widthDp = 320, heightDp = 686)
@Composable private fun PreviewDateStillOn() = DateStillOnAlert("Leonie") {}
