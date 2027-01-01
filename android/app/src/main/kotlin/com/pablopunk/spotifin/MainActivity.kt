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
        pendingLink = playSearchLink(intent)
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
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val link = playSearchLink(intent) ?: return
        val channel = deepLinkChannel
        if (channel == null) {
            pendingLink = link
        } else {
            channel.invokeMethod("onLink", link)
        }
    }

    private fun playSearchLink(intent: Intent?): String? {
        if (intent?.action != MediaStore.INTENT_ACTION_MEDIA_PLAY_FROM_SEARCH) return null
        val query = spokenQuery(intent)
        return Uri.Builder().scheme("spotifin").authority("play")
            .appendQueryParameter("q", query).build().toString()
    }

    private fun spokenQuery(intent: Intent): String {
        val query = intent.getStringExtra(SearchManager.QUERY).orEmpty().trim()
        if (query.isNotEmpty()) return query
        return listOf(
            MediaStore.EXTRA_MEDIA_PLAYLIST,
            MediaStore.EXTRA_MEDIA_TITLE,
            MediaStore.EXTRA_MEDIA_ALBUM,
            MediaStore.EXTRA_MEDIA_ARTIST,
        ).firstNotNullOfOrNull { key -> intent.getStringExtra(key)?.trim()?.ifEmpty { null } }
            .orEmpty()
    }
}
