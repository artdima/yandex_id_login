package ru.artdima.yandex_id_login

import android.app.Activity
import android.content.Context
import android.content.Intent
import com.yandex.authsdk.YandexAuthLoginOptions
import com.yandex.authsdk.YandexAuthOptions
import com.yandex.authsdk.YandexAuthResult
import com.yandex.authsdk.YandexAuthSdk
import com.yandex.authsdk.internal.strategy.LoginType

/** The part of the Yandex authsdk the plugin needs, behind a seam for tests. */
internal interface AuthGateway {
    /** Builds the intent that starts the sign-in screen. */
    fun createIntent(
        activity: Activity,
        webOnly: Boolean,
    ): Intent

    /** Interprets what the sign-in screen returned. */
    fun parseResult(
        resultCode: Int,
        data: Intent?,
    ): AuthOutcome
}

/**
 * [AuthGateway] backed by the real SDK.
 *
 * The constructor throws when the app manifest has no `YANDEX_CLIENT_ID`.
 */
internal class YandexAuthGateway(
    context: Context,
) : AuthGateway {
    private val sdk: YandexAuthSdk = YandexAuthSdk.create(YandexAuthOptions(context))

    override fun createIntent(
        activity: Activity,
        webOnly: Boolean,
    ): Intent {
        val loginType = if (webOnly) LoginType.CHROME_TAB else LoginType.NATIVE
        return sdk.contract.createIntent(activity, YandexAuthLoginOptions(loginType))
    }

    override fun parseResult(
        resultCode: Int,
        data: Intent?,
    ): AuthOutcome = sdk.contract.parseResult(resultCode, data).toOutcome()
}

private const val ERROR_ACCESS_DENIED = "access_denied"

/** Maps the SDK result to the plugin's own outcome type. */
internal fun YandexAuthResult.toOutcome(): AuthOutcome =
    when (this) {
        is YandexAuthResult.Success -> AuthOutcome.Success(token.value, token.expiresIn)

        is YandexAuthResult.Failure ->
            if (exception.errors.contains(ERROR_ACCESS_DENIED)) {
                // The user declined access on the Yandex consent screen.
                AuthOutcome.Cancelled(Wire.REASON_USER)
            } else {
                AuthOutcome.Failure(Wire.CODE_SDK_ERROR, exception.errors.joinToString())
            }

        YandexAuthResult.Cancelled -> AuthOutcome.Cancelled(Wire.REASON_USER)
    }
