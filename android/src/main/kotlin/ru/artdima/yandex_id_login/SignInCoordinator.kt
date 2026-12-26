package ru.artdima.yandex_id_login

import android.app.Activity
import android.content.Intent

/**
 * Runs one sign-in at a time and guarantees a single reply per request.
 *
 * All methods must be called on the main thread, which is where Flutter
 * delivers method calls and activity results.
 */
internal class SignInCoordinator(
    private val gatewayFactory: () -> AuthGateway,
) {
    private var activity: Activity? = null
    private var gateway: AuthGateway? = null
    private var pendingReply: ((Map<String, Any?>) -> Unit)? = null

    fun attach(activity: Activity) {
        this.activity = activity
    }

    /**
     * Forgets the activity. A sign-in that is still waiting for its result
     * survives a configuration change but fails when the activity is gone.
     */
    fun detach(isConfigChange: Boolean) {
        activity = null
        if (!isConfigChange) {
            complete(
                AuthOutcome.Failure(
                    Wire.CODE_NO_ACTIVITY,
                    "The activity was destroyed during sign-in.",
                ),
            )
        }
    }

    fun signIn(
        webOnly: Boolean,
        reply: (Map<String, Any?>) -> Unit,
    ) {
        if (pendingReply != null) {
            reply(AuthOutcome.Failure(Wire.CODE_BUSY, "Another sign-in is in progress.").toWire())
            return
        }
        val activity = activity
        if (activity == null) {
            reply(
                AuthOutcome
                    .Failure(Wire.CODE_NO_ACTIVITY, "There is no foreground activity.")
                    .toWire(),
            )
            return
        }
        val gateway =
            try {
                gateway ?: gatewayFactory().also { gateway = it }
            } catch (e: RuntimeException) {
                reply(
                    AuthOutcome
                        .Failure(
                            Wire.CODE_NOT_CONFIGURED,
                            "YANDEX_CLIENT_ID is missing from the app's manifestPlaceholders" +
                                " (${e.message}).",
                        ).toWire(),
                )
                return
            }

        pendingReply = reply
        try {
            activity.startActivityForResult(gateway.createIntent(activity, webOnly), REQUEST_CODE)
        } catch (e: RuntimeException) {
            complete(AuthOutcome.Failure(Wire.CODE_SDK_ERROR, e.message))
        }
    }

    /**
     * Does nothing: the sign-in screen always reports its own result through
     * [onActivityResult], including when the user backs out of it.
     */
    fun cancel() = Unit

    /** Returns true when the result belonged to this plugin. */
    fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val gateway = gateway
        if (pendingReply == null || gateway == null) return true
        val outcome =
            try {
                gateway.parseResult(resultCode, data)
            } catch (e: RuntimeException) {
                AuthOutcome.Failure(Wire.CODE_SDK_ERROR, e.message)
            }
        complete(outcome)
        return true
    }

    private fun complete(outcome: AuthOutcome) {
        val reply = pendingReply ?: return
        pendingReply = null
        reply(outcome.toWire())
    }

    companion object {
        /** "YI" in ASCII. Fits the 16-bit limit of fragment-hosted activities. */
        const val REQUEST_CODE = 0x5949
    }
}
