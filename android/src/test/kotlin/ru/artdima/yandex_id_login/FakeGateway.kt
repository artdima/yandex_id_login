package ru.artdima.yandex_id_login

import android.app.Activity
import android.content.Intent
import org.mockito.Mockito

/** Scriptable [AuthGateway] for unit tests. */
internal class FakeGateway : AuthGateway {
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
