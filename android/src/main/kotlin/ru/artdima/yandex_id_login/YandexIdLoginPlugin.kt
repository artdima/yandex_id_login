package ru.artdima.yandex_id_login

import android.content.Intent
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.PluginRegistry

/** Flutter plugin entry point for Yandex ID sign-in on Android. */
class YandexIdLoginPlugin() :
    FlutterPlugin,
    MethodCallHandler,
    ActivityAware,
    PluginRegistry.ActivityResultListener {
    private var channel: MethodChannel? = null
    private var coordinator: SignInCoordinator? = null
    private var activityBinding: ActivityPluginBinding? = null

    /** Lets unit tests supply a coordinator with a fake gateway. */
    internal constructor(coordinator: SignInCoordinator) : this() {
        this.coordinator = coordinator
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        if (coordinator == null) {
            coordinator = SignInCoordinator { YandexAuthGateway(context) }
        }
        channel =
            MethodChannel(binding.binaryMessenger, Wire.CHANNEL).also {
                it.setMethodCallHandler(this)
            }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(
        call: MethodCall,
        result: Result,
    ) {
        val coordinator = coordinator
        if (coordinator == null) {
            result.notImplemented()
            return
        }
        when (call.method) {
            Wire.METHOD_SIGN_IN -> {
                val webOnly = call.argument<String>(Wire.ARG_STRATEGY) == Wire.STRATEGY_WEB_ONLY
                coordinator.signIn(webOnly) { reply -> result.success(reply) }
            }

            Wire.METHOD_CANCEL -> {
                coordinator.cancel()
                result.success(null)
            }

            else -> {
                result.notImplemented()
            }
        }
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) = attach(binding)

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = attach(binding)

    override fun onDetachedFromActivityForConfigChanges() = detach(isConfigChange = true)

    override fun onDetachedFromActivity() = detach(isConfigChange = false)

    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ): Boolean = coordinator?.onActivityResult(requestCode, resultCode, data) ?: false

    private fun attach(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addActivityResultListener(this)
        coordinator?.attach(binding.activity)
    }

    private fun detach(isConfigChange: Boolean) {
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
        coordinator?.detach(isConfigChange)
    }
}
