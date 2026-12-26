package ru.artdima.yandex_id_login

import com.yandex.authsdk.internal.strategy.LoginType
import kotlin.test.Test
import kotlin.test.assertEquals

/** Guards the authsdk API surface the plugin depends on. */
internal class AuthSdkLinkTest {
    @Test
    fun loginTypes_usedByThePlugin_exist() {
        assertEquals("NATIVE", LoginType.NATIVE.name)
        assertEquals("CHROME_TAB", LoginType.CHROME_TAB.name)
    }
}
