package ru.artdima.yandex_id_login

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

internal class WireTest {
    @Test
    fun success_isEncodedWithTokenAndLifetime() {
        assertEquals(
            mapOf("status" to "success", "token" to "tok", "expiresIn" to 3600L),
            AuthOutcome.Success("tok", 3600L).toWire(),
        )
    }

    @Test
    fun cancelled_isEncodedWithReason() {
        assertEquals(
            mapOf("status" to "cancelled", "reason" to "user"),
            AuthOutcome.Cancelled(Wire.REASON_USER).toWire(),
        )
    }

    @Test
    fun failure_isEncodedWithCodeAndMessage() {
        assertEquals(
            mapOf("status" to "failure", "code" to "sdk_error", "message" to "why"),
            AuthOutcome.Failure(Wire.CODE_SDK_ERROR, "why").toWire(),
        )
    }

    @Test
    fun failure_withoutMessage_keepsTheKeyWithNull() {
        assertEquals(
            mapOf("status" to "failure", "code" to "busy", "message" to null),
            AuthOutcome.Failure(Wire.CODE_BUSY, null).toWire(),
        )
    }

    @Test
    fun protocolConstants_matchTheDartSide() {
        assertEquals("yandex_id_login", Wire.CHANNEL)
        assertEquals("signIn", Wire.METHOD_SIGN_IN)
        assertEquals("cancel", Wire.METHOD_CANCEL)
        assertEquals("strategy", Wire.ARG_STRATEGY)
        assertEquals("webOnly", Wire.STRATEGY_WEB_ONLY)
        assertEquals("user", Wire.REASON_USER)
        assertEquals("busy", Wire.CODE_BUSY)
        assertEquals("not_configured", Wire.CODE_NOT_CONFIGURED)
        assertEquals("no_activity", Wire.CODE_NO_ACTIVITY)
        assertEquals("sdk_error", Wire.CODE_SDK_ERROR)
    }

    @Test
    fun success_toString_neverRevealsTheToken() {
        assertFalse(AuthOutcome.Success("secret-token", 1L).toString().contains("secret-token"))
    }
}
