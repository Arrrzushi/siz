package com.siz.siz

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        WidgetStore.save(applicationContext, call.arguments as String?)
                        TodoWidgetProvider.refreshAll(applicationContext)
                        result.success(null)
                    }
                    "openedFrom" -> {
                        result.success(intent?.getStringExtra(TodoWidgetProvider.EXTRA_OPEN))
                        intent?.removeExtra(TodoWidgetProvider.EXTRA_OPEN)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra(TodoWidgetProvider.EXTRA_OPEN)?.let {
            channel?.invokeMethod("open", it)
            intent.removeExtra(TodoWidgetProvider.EXTRA_OPEN)
        }
    }

    companion object {
        private const val CHANNEL = "com.siz.siz/widget"
    }
}
