package com.shibaji.cutcraft.cutcraft_video_editor

import com.cutcraft.video_editor.VideoEnginePlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        VideoEnginePlugin(this, flutterEngine.dartExecutor.binaryMessenger)
    }
}
