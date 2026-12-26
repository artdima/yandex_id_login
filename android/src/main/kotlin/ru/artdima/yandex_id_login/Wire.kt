package ru.artdima.yandex_id_login

/**
 * Names and values of the method channel protocol.
 *
 * Must stay in sync with `lib/src/wire.dart` and the iOS `WireResult`.
 */
internal object Wire {
    const val CHANNEL = "yandex_id_login"

    const val METHOD_SIGN_IN = "signIn"
    const val METHOD_CANCEL = "cancel"
    const val ARG_STRATEGY = "strategy"
    const val STRATEGY_WEB_ONLY = "webOnly"

    const val REASON_USER = "user"

    const val CODE_BUSY = "busy"
    const val CODE_NOT_CONFIGURED = "not_configured"
    const val CODE_NO_ACTIVITY = "no_activity"
    const val CODE_SDK_ERROR = "sdk_error"
}

/** Encodes the outcome as the reply of the `signIn` channel method. */
internal fun AuthOutcome.toWire(): Map<String, Any?> =
    when (this) {
        is AuthOutcome.Success ->
            mapOf("status" to "success", "token" to token, "expiresIn" to expiresIn)

        is AuthOutcome.Cancelled ->
            mapOf("status" to "cancelled", "reason" to reason)

        is AuthOutcome.Failure ->
            mapOf("status" to "failure", "code" to code, "message" to message)
    }
