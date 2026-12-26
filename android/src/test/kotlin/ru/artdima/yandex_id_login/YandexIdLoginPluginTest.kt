package ru.artdima.yandex_id_login

import android.app.Activity
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.mockito.Mockito
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class YandexIdLoginPluginTest {
    private val gateway = FakeGateway()
    private val plugin = YandexIdLoginPlugin(SignInCoordinator { gateway })
    private val activity: Activity = Mockito.mock(Activity::class.java)
    private val binding: ActivityPluginBinding =
        Mockito.mock(ActivityPluginBinding::class.java).also {
            Mockito.`when`(it.activity).thenReturn(activity)
        }
    private val result: MethodChannel.Result = Mockito.mock(MethodChannel.Result::class.java)

    private fun signIn(strategy: String?) {
        val arguments = strategy?.let { mapOf("strategy" to it) }
        plugin.onMethodCall(MethodCall("signIn", arguments), result)
    }

    @Test
    fun unknownMethod_repliesNotImplemented() {
        plugin.onMethodCall(MethodCall("unknown", null), result)

        Mockito.verify(result).notImplemented()
        Mockito.verifyNoMoreInteractions(result)
    }

    @Test
    fun pluginWithoutEngine_repliesNotImplemented() {
        YandexIdLoginPlugin().onMethodCall(MethodCall("signIn", null), result)

        Mockito.verify(result).notImplemented()
        Mockito.verifyNoMoreInteractions(result)
    }

    @Test
    fun cancel_repliesNull() {
        plugin.onMethodCall(MethodCall("cancel", null), result)

        Mockito.verify(result).success(null)
        Mockito.verifyNoMoreInteractions(result)
    }

    @Test
    fun signIn_parsesTheStrategyArgument() {
        plugin.onAttachedToActivity(binding)

        for (strategy in listOf("webOnly", "appFirst", null, "somethingElse")) {
            signIn(strategy)
            plugin.onActivityResult(SignInCoordinator.REQUEST_CODE, Activity.RESULT_OK, null)
        }

        assertEquals(listOf(true, false, false, false), gateway.webOnlyFlags)
    }

    @Test
    fun signIn_repliesWithTheEncodedOutcome_afterTheActivityResult() {
        plugin.onAttachedToActivity(binding)

        signIn("appFirst")
        Mockito.verifyNoInteractions(result)

        assertTrue(plugin.onActivityResult(SignInCoordinator.REQUEST_CODE, Activity.RESULT_OK, null))
        Mockito.verify(result).success(
            mapOf("status" to "success", "token" to "tok", "expiresIn" to 60L),
        )
        Mockito.verifyNoMoreInteractions(result)
    }

    @Test
    fun signIn_withoutActivity_repliesNoActivity() {
        signIn("appFirst")

        Mockito.verify(result).success(
            mapOf(
                "status" to "failure",
                "code" to "no_activity",
                "message" to "There is no foreground activity.",
            ),
        )
    }

    @Test
    fun activityResult_ofAnotherRequest_isNotConsumed() {
        plugin.onAttachedToActivity(binding)

        assertFalse(plugin.onActivityResult(1, Activity.RESULT_OK, null))
    }

    @Test
    fun activityBinding_registersAndRemovesTheResultListener() {
        plugin.onAttachedToActivity(binding)
        Mockito.verify(binding).addActivityResultListener(plugin)

        plugin.onDetachedFromActivity()
        Mockito.verify(binding).removeActivityResultListener(plugin)
    }

    @Test
    fun activityDestroyed_duringSignIn_repliesNoActivity() {
        plugin.onAttachedToActivity(binding)
        signIn("appFirst")

        plugin.onDetachedFromActivity()

        Mockito.verify(result).success(
            mapOf(
                "status" to "failure",
                "code" to "no_activity",
                "message" to "The activity was destroyed during sign-in.",
            ),
        )
    }

    @Test
    fun configurationChange_duringSignIn_keepsItPending() {
        plugin.onAttachedToActivity(binding)
        signIn("appFirst")

        plugin.onDetachedFromActivityForConfigChanges()
        Mockito.verifyNoInteractions(result)
        plugin.onReattachedToActivityForConfigChanges(binding)

        plugin.onActivityResult(SignInCoordinator.REQUEST_CODE, Activity.RESULT_OK, null)
        Mockito.verify(result).success(
            mapOf("status" to "success", "token" to "tok", "expiresIn" to 60L),
        )
    }
}
