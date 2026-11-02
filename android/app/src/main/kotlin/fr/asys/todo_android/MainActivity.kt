package fr.asys.todo_android

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import android.os.Handler
import android.os.Looper

class MainActivity : FlutterActivity() {
    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "todo/git").setMethodCallHandler { call, result ->
            // Le réseau et le disque ne doivent jamais bloquer le thread UI.
            executor.execute {
                try {
                    val args = call.arguments as Map<*, *>
                    val value = GitBridge.handle(call.method, args)
                    main.post { result.success(value) }
                } catch (e: Throwable) {
                    main.post { result.error("git", GitBridge.describe(e), null) }
                }
            }
        }
    }
}
