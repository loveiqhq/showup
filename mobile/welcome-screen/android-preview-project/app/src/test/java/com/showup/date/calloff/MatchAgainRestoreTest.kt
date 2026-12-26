/*
 * MatchAgainRestoreTest.kt
 * ShowUp · Match again's shown answer survives a recreation (font scale, dark mode, locale, process death) (SHOWUP-215)
 */
package com.showup.date.calloff

import androidx.compose.ui.test.ExperimentalTestApi
import org.junit.Rule
import androidx.compose.ui.test.junit4.StateRestorationTester
import androidx.compose.ui.test.junit4.createComposeRule
import com.showup.date.MatchAnswer
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@OptIn(ExperimentalTestApi::class)
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class MatchAgainRestoreTest {
    @get:Rule val compose = createComposeRule()

    private val store = object : CallOffStore {
        override suspend fun request(dateId: String) = error("not used")
        override suspend fun answer(dateId: String, answer: CallOffAnswerKind, entry: AnswerEntry) = error("not used")
        override suspend fun matchAgain(dateId: String, answer: MatchAnswer) = true
    }

    @Test
    fun `a recreation after a tap shows the tap, not the route's first answer`() {
        val tester = StateRestorationTester(compose)
        lateinit var model: MatchAgainModel
        tester.setContent { model = rememberMatchAgain("d1", "yes", store, CoroutineScope(Dispatchers.Unconfined)) }
        compose.runOnIdle { assertEquals(MatchAnswer.Yes, model.answer) }
        compose.runOnIdle { model.tap(MatchAnswer.No) }
        tester.emulateSavedInstanceStateRestore()
        compose.runOnIdle { assertEquals(MatchAnswer.No, model.answer) }
    }

    @Test
    fun `another date starts from its own route answer`() {
        lateinit var model: MatchAgainModel
        compose.setContent { model = rememberMatchAgain("d2", null, store, CoroutineScope(Dispatchers.Unconfined)) }
        compose.runOnIdle { assertEquals(null, model.answer) }
    }
}
