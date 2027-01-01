package com.pablopunk.spotifin

import android.app.SearchManager
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.MediaStore
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var deepLinkChannel: MethodChannel? = null
    private var pendingLink: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        if (savedInstanceState == null && !launchedFromHistory(intent)) {
            pendingLink = playSearchLink(intent)
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "spotifin/deep-link")
        channel.setMethodCallHandler { call, result ->
            if (call.method == "getInitialLink") {
                result.success(pendingLink)
                pendingLink = null
            } else {
                result.notImplemented()
            }
        }
        deepLinkChannel = channel
        pendingLink?.let(::pushLink)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        playSearchLink(intent)?.let(::pushLink)
    }

    /// An engine that outlived an earlier activity never asks for the initial
    /// link again, so every request is also pushed; Dart drops repeats.
    private fun pushLink(link: String) {
        pendingLink = link
        val channel = deepLinkChannel ?: return
        channel.invokeMethod("onLink", link, object : MethodChannel.Result {
            override fun success(result: Any?) {
                if (pendingLink == link) pendingLink = null
            }

            override fun error(code: String, message: String?, details: Any?) {}

            override fun notImplemented() {}
        })
    }

    private fun launchedFromHistory(intent: Intent?): Boolean =
        ((intent?.flags ?: 0) and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0

    private fun playSearchLink(intent: Intent?): String? {
        if (intent?.action != MediaStore.INTENT_ACTION_MEDIA_PLAY_FROM_SEARCH) return null
        val artist = extra(intent, MediaStore.EXTRA_MEDIA_ARTIST)
        val item = listOf(
            MediaStore.EXTRA_MEDIA_PLAYLIST,
            MediaStore.EXTRA_MEDIA_TITLE,
            MediaStore.EXTRA_MEDIA_ALBUM,
        ).firstNotNullOfOrNull { key -> extra(intent, key) }
        val hasStructuredRequest = item != null || artist != null
        val query = if (hasStructuredRequest) item.orEmpty() else extra(intent, SearchManager.QUERY).orEmpty()
        val builder = Uri.Builder().scheme("spotifin").authority("play")
            .appendQueryParameter("q", query)
        artist?.let { builder.appendQueryParameter("artist", it) }
        return builder.build().toString()
    }

    private fun extra(intent: Intent, key: String): String? =
        intent.getStringExtra(key)?.trim()?.ifEmpty { null }
}
