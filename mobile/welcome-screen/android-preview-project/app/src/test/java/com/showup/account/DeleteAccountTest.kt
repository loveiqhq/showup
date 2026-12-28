/*
 * DeleteAccountTest.kt
 * ShowUp · deleting the account: refused while a date is on, with the ticket's alert (Date 12, SHOWUP-219)
 */
package com.showup.account

import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.runComposeUiTest
import com.showup.api.CallFailure
import com.showup.api.InMemoryTokenStore
import com.showup.api.Outcome
import com.showup.api.ShowUpApi
import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@OptIn(ExperimentalTestApi::class)
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class DeleteAccountTest {
    private fun answered(code: Int, body: String = ""): Outcome<DeletionAnswer> {
        val server = MockWebServer()
        lateinit var answer: Outcome<DeletionAnswer>
        server.enqueue(MockResponse().setResponseCode(code).setHeader("Content-Type", "application/json").setBody(body))
        server.start()
        runTest { answer = requestAccountDeletion(ShowUpApi(baseUrl = server.url("/").toString(), tokens = InMemoryTokenStore(access = "t"))) }
        assertEquals("/account/delete-request", server.takeRequest().path)
        server.shutdown()
        return answer
    }

    @Test
    fun `a refusal while a date is on carries the other person's name`() = assertEquals(
        Outcome.Ok(DeletionAnswer.DateStillOn("Leonie")),
        answered(409, """{"statusCode":409,"code":"date_active","error":"date_active","message":"x","name":"Leonie"}"""),
    )

    @Test
    fun `with no date it is requested, and any other answer is a failure, never the alert`() {
        assertEquals(Outcome.Ok(DeletionAnswer.Requested), answered(202))
        assertEquals(Outcome.Failed(CallFailure.Server), answered(409, """{"code":"other","name":"Leonie"}"""))
        assertEquals(Outcome.Failed(CallFailure.Server), answered(409, "not json"))
        assertEquals(Outcome.Failed(CallFailure.Server), answered(500))
    }

    @Test
    fun `the alert reads the ticket, and OK is its one button and closes it`() = runComposeUiTest {
        var closed = 0
        setContent { DateStillOnAlert("Leonie") { closed++ } }
        onNodeWithText("Your date is still on").assertIsDisplayed()
        onNodeWithText("You can delete your account once your date with Leonie has ended.").assertIsDisplayed()
        assertEquals(1, onAllNodes(hasClickAction()).fetchSemanticsNodes().size)
        onNodeWithText("OK").performClick()
        assertEquals(1, closed)
    }
}
