package ru.artdima.yandex_id_login

import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.mockito.Mockito
import kotlin.test.Test

internal class YandexIdLoginPluginTest {
    @Test
    fun onMethodCall_unknownMethod_repliesNotImplemented() {
        val plugin = YandexIdLoginPlugin()
        val result: MethodChannel.Result = Mockito.mock(MethodChannel.Result::class.java)

        plugin.onMethodCall(MethodCall("unknown", null), result)

        Mockito.verify(result).notImplemented()
        Mockito.verifyNoMoreInteractions(result)
    }
}
