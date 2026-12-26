package ru.artdima.yandex_id_login

/** How a sign-in attempt ended, independent of the Yandex SDK types. */
internal sealed interface AuthOutcome {
    data class Success(
        val token: String,
        val expiresIn: Long,
    ) : AuthOutcome {
        /** Never includes the token, so outcomes are safe to log. */
        override fun toString(): String = "Success(token=***, expiresIn=$expiresIn)"
    }

    data class Cancelled(
        val reason: String,
    ) : AuthOutcome

    data class Failure(
        val code: String,
        val message: String?,
    ) : AuthOutcome
}
