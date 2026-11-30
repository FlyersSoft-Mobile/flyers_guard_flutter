package com.flyerssoft.flyers_guard

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.annotation.NonNull
import com.flyerssoft.guard.FlyersGuard
import com.flyerssoft.guard.FlyersGuardLicenseException
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * Method-channel bridge over the prebuilt FlyersGuard Android SDK. Holds no
 * detection or license logic of its own -- every call is delegated to the
 * obfuscated `com.flyerssoft.guard.FlyersGuard` in the vendored AAR, which
 * validates the license and gates the checks natively.
 */
class FlyersGuardPlugin : FlutterPlugin, MethodCallHandler {

    private lateinit var channel: MethodChannel
    private var appContext: Context? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "flyers_guard")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        appContext = null
    }

    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
        val context = appContext
        if (context == null) {
            result.error("NO_CONTEXT", "Plugin not attached to a context", null)
            return
        }
        when (call.method) {
            "initialize" -> runOffThread(result) {
                FlyersGuard.initialize(
                    context,
                    call.argument<String>("packageId") ?: "",
                    call.argument<String>("clientId") ?: "",
                    call.argument<String>("licenseKey") ?: "",
                ).toMap()
            }
            "getRootCheckReport" -> runOffThread(result) {
                FlyersGuard.getRootCheckReport(context)
            }
            "isDeviceCompromised" -> runOffThread(result) {
                val backendUrl = call.argument<String>("backendUrl") ?: ""
                val projectNumber = call.argument<String>("projectNumber")?.toLongOrNull()
                FlyersGuard.isDeviceCompromised(context, backendUrl, projectNumber)
            }
            else -> result.notImplemented()
        }
    }

    /** Runs [block] off the main thread and replies on the main thread. */
    private fun runOffThread(result: Result, block: () -> Any?) = Thread {
        try {
            val value = block()
            mainHandler.post { result.success(value) }
        } catch (e: FlyersGuardLicenseException) {
            mainHandler.post { result.error(FlyersGuard.LICENSE_ERROR_CODE, e.reason, e.reason) }
        } catch (e: Exception) {
            mainHandler.post { result.error("INTERNAL", e.message, null) }
        }
    }.start()
}
