package com.flyerssoft.rooted_detector

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.annotation.NonNull
import com.flyerssoft.rooteddetector.RootedDetector
import com.flyerssoft.rooteddetector.RootedDetectorLicenseException
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * Method-channel bridge over the prebuilt RootedDetector Android SDK. Holds no
 * detection or license logic of its own -- every call is delegated to the
 * obfuscated `com.flyerssoft.rooteddetector.RootedDetector` in the vendored AAR, which
 * validates the license and gates the checks natively.
 */
class RootedDetectorPlugin : FlutterPlugin, MethodCallHandler {

    private lateinit var channel: MethodChannel
    private var appContext: Context? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "rooted_detector")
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
                RootedDetector.initialize(
                    context,
                    call.argument<String>("packageId") ?: "",
                    call.argument<String>("clientId") ?: "",
                    call.argument<String>("licenseKey") ?: "",
                ).toMap()
            }
            "getRootCheckReport" -> runOffThread(result) {
                RootedDetector.getRootCheckReport(context)
            }
            "isDeviceCompromised" -> runOffThread(result) {
                val backendUrl = call.argument<String>("backendUrl") ?: ""
                val projectNumber = call.argument<String>("projectNumber")?.toLongOrNull()
                RootedDetector.isDeviceCompromised(context, backendUrl, projectNumber)
            }
            "recordError" -> runOffThread(result) {
                RootedDetector.recordError(
                    context,
                    call.argument<String>("type") ?: "UnknownError",
                    call.argument<String>("message"),
                    call.argument<String>("stackTrace"),
                    call.argument<Boolean>("fatal") ?: false,
                    call.argument<String>("source") ?: "flutter",
                )
                null
            }
            else -> result.notImplemented()
        }
    }

    /** Runs [block] off the main thread and replies on the main thread. */
    private fun runOffThread(result: Result, block: () -> Any?) = Thread {
        try {
            val value = block()
            mainHandler.post { result.success(value) }
        } catch (e: RootedDetectorLicenseException) {
            mainHandler.post { result.error(RootedDetector.LICENSE_ERROR_CODE, e.reason, e.reason) }
        } catch (e: Exception) {
            mainHandler.post { result.error("INTERNAL", e.message, null) }
        }
    }.start()
}
