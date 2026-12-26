package ru.artdima.yandex_id_login

import android.app.Activity
import android.content.Intent
import org.mockito.Mockito
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class SignInCoordinatorTest {
    private class FakeGateway : AuthGateway {
        val intent: Intent = Mockito.mock(Intent::class.java)
        val webOnlyFlags = mutableListOf<Boolean>()
        var createIntentError: RuntimeException? = null
        var outcome: AuthOutcome = AuthOutcome.Success("tok", 60L)
        var parseError: RuntimeException? = null

        override fun createIntent(
            activity: Activity,
            webOnly: Boolean,
        ): Intent {
            webOnlyFlags += webOnly
            createIntentError?.let { throw it }
            return intent
        }

        override fun parseResult(
            resultCode: Int,
            data: Intent?,
        ): AuthOutcome {
            parseError?.let { throw it }
            return outcome
        }
    }

    private val gateway = FakeGateway()
    private var factoryError: RuntimeException? = null
    private var factoryCalls = 0
    private val coordinator =
        SignInCoordinator {
            factoryCalls++
            factoryError?.let { throw it }
            gateway
        }
    private val activity: Activity = Mockito.mock(Activity::class.java)
    private val replies = mutableListOf<Map<String, Any?>>()

    private fun signIn(webOnly: Boolean = false) = coordinator.signIn(webOnly) { replies += it }

    private fun deliverResult() = coordinator.onActivityResult(SignInCoordinator.REQUEST_CODE, Activity.RESULT_OK, null)

    private fun failure(
        code: String,
        message: String?,
    ): Map<String, Any?> = mapOf("status" to "failure", "code" to code, "message" to message)

    @Test
    fun signIn_withoutActivity_failsWithNoActivity() {
        signIn()

        assertEquals(listOf(failure("no_activity", "There is no foreground activity.")), replies)
        assertEquals(0, factoryCalls)
    }

    @Test
    fun signIn_startsTheSdkScreenOnce_andRepliesWithItsResult() {
        coordinator.attach(activity)

        signIn()
        Mockito.verify(activity).startActivityForResult(gateway.intent, SignInCoordinator.REQUEST_CODE)
        assertTrue(replies.isEmpty(), "must wait for the activity result")

        assertTrue(deliverResult())
        assertEquals(
            listOf<Map<String, Any?>>(
                mapOf("status" to "success", "token" to "tok", "expiresIn" to 60L),
            ),
            replies,
        )
    }

    @Test
    fun signIn_passesTheWebOnlyFlagToTheGateway() {
        coordinator.attach(activity)

        signIn(webOnly = true)
        deliverResult()
        signIn(webOnly = false)

        assertEquals(listOf(true, false), gateway.webOnlyFlags)
    }

    @Test
    fun secondSignIn_whileOneIsPending_isBusy_andTheFirstStillCompletes() {
        coordinator.attach(activity)
        signIn()

        signIn()
        assertEquals(listOf(failure("busy", "Another sign-in is in progress.")), replies)

        deliverResult()
        assertEquals(2, replies.size)
        assertEquals("success", replies[1]["status"])
        Mockito.verify(activity, Mockito.times(1)).startActivityForResult(gateway.intent, SignInCoordinator.REQUEST_CODE)
    }

    @Test
    fun foreignRequestCode_isNotConsumed_andLeavesTheSignInPending() {
        coordinator.attach(activity)
        signIn()

        assertFalse(coordinator.onActivityResult(1, Activity.RESULT_OK, null))
        assertTrue(replies.isEmpty())

        deliverResult()
        assertEquals(1, replies.size)
    }

    @Test
    fun ownRequestCode_withoutPendingSignIn_isConsumedQuietly() {
        coordinator.attach(activity)

        assertTrue(deliverResult())
        assertTrue(replies.isEmpty())
    }

    @Test
    fun missingClientId_failsWithNotConfigured_andTheNextSignInCanSucceed() {
        coordinator.attach(activity)
        factoryError = IllegalStateException("no client id")

        signIn()
        assertEquals("not_configured", replies.single()["code"])
        assertTrue((replies.single()["message"] as String).contains("YANDEX_CLIENT_ID"))
        Mockito.verifyNoInteractions(activity)

        factoryError = null
        signIn()
        deliverResult()
        assertEquals("success", replies.last()["status"])
        assertEquals(2, factoryCalls)
    }

    @Test
    fun gatewayIsCreatedOnce_andReused() {
        coordinator.attach(activity)

        signIn()
        deliverResult()
        signIn()
        deliverResult()

        assertEquals(1, factoryCalls)
    }

    @Test
    fun failureToStartTheScreen_isAnSdkError_andDoesNotBlockTheNextSignIn() {
        coordinator.attach(activity)
        gateway.createIntentError = IllegalArgumentException("boom")

        signIn()
        assertEquals(listOf(failure("sdk_error", "boom")), replies)

        gateway.createIntentError = null
        signIn()
        deliverResult()
        assertEquals("success", replies.last()["status"])
    }

    @Test
    fun activityDestroyed_whilePending_failsWithNoActivity() {
        coordinator.attach(activity)
        signIn()

        coordinator.detach(isConfigChange = false)

        assertEquals(
            listOf(failure("no_activity", "The activity was destroyed during sign-in.")),
            replies,
        )
    }

    @Test
    fun configurationChange_keepsTheSignInPending_andDeliversTheResultLater() {
        coordinator.attach(activity)
        signIn()

        coordinator.detach(isConfigChange = true)
        assertTrue(replies.isEmpty())
        coordinator.attach(Mockito.mock(Activity::class.java))

        deliverResult()
        assertEquals("success", replies.single()["status"])
    }

    @Test
    fun resultIsDeliveredExactlyOnce() {
        coordinator.attach(activity)
        signIn()

        assertTrue(deliverResult())
        assertTrue(deliverResult())
        coordinator.detach(isConfigChange = false)

        assertEquals(1, replies.size)
    }

    @Test
    fun cancelledAndFailedOutcomes_passThroughUnchanged() {
        coordinator.attach(activity)

        gateway.outcome = AuthOutcome.Cancelled("user")
        signIn()
        deliverResult()
        gateway.outcome = AuthOutcome.Failure("sdk_error", "server_error")
        signIn()
        deliverResult()

        assertEquals(
            listOf<Map<String, Any?>>(
                mapOf("status" to "cancelled", "reason" to "user"),
                failure("sdk_error", "server_error"),
            ),
            replies,
        )
    }

    @Test
    fun errorWhileParsingTheResult_isAnSdkError() {
        coordinator.attach(activity)
        gateway.parseError = IllegalStateException("bad extras")
        signIn()

        deliverResult()

        assertEquals(listOf(failure("sdk_error", "bad extras")), replies)
    }

    @Test
    fun cancel_doesNotCompleteThePendingSignIn() {
        coordinator.attach(activity)
        signIn()

        coordinator.cancel()

        assertTrue(replies.isEmpty())
    }
}
