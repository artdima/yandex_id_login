package ru.artdima.yandex_id_login

import com.yandex.authsdk.YandexAuthException
import com.yandex.authsdk.YandexAuthResult
import com.yandex.authsdk.YandexAuthToken
import kotlin.test.Test
import kotlin.test.assertEquals

internal class AuthGatewayTest {
    @Test
    fun success_carriesTokenAndLifetime() {
        val result = YandexAuthResult.Success(YandexAuthToken("tok", 3600L, "client_id"))

        assertEquals(AuthOutcome.Success("tok", 3600L), result.toOutcome())
    }

    @Test
    fun cancelled_isAUserCancellation() {
        assertEquals(
            AuthOutcome.Cancelled("user"),
            YandexAuthResult.Cancelled.toOutcome(),
        )
    }

    @Test
    fun failure_becomesAnSdkErrorWithTheSdkErrorCodes() {
        val result =
            YandexAuthResult.Failure(YandexAuthException(arrayOf("invalid_scope", "server_error")))

        assertEquals(
            AuthOutcome.Failure("sdk_error", "invalid_scope, server_error"),
            result.toOutcome(),
        )
    }

    @Test
    fun accessDenied_isAUserCancellation() {
        val result = YandexAuthResult.Failure(YandexAuthException("access_denied"))

        assertEquals(AuthOutcome.Cancelled("user"), result.toOutcome())
    }
}
