package com.watsuwo.odekake

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// アプリロック (local_auth) の本人確認の画面は FragmentActivity の上でしか出せない
class MainActivity : FlutterFragmentActivity() {
    // 共有シート (ACTION_SEND) で届いた文を Dart に渡す (lib/data/share_receiver.dart)。
    // Dart は takeShared で起動のきっかけになった分を受け取り、そのあとは shared で届く。
    // Dart が聞き始めるまで (ペアリングの前など) に届いた分は持っておく。iOS は ShareReceiverPlugin.swift
    private var channel: MethodChannel? = null
    private var pending: String? = null
    private var listening = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.watsuwo.odekake/share").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeShared" -> {
                        listening = true
                        result.success(pending)
                        pending = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannels()
        // 画面の回転などで作り直したときは、同じ共有をもう一度受け取らない
        if (savedInstanceState == null) receive(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        receive(intent)
    }

    private fun receive(intent: Intent?) {
        if (intent == null || intent.action != Intent.ACTION_SEND) return
        if (intent.type?.startsWith("text/") != true) return
        // 履歴 (最近使ったアプリ) から開き直したときは、前の共有がもう一度届くので使わない
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        val text = listOfNotNull(
            intent.getStringExtra(Intent.EXTRA_SUBJECT),
            intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString(),
        ).map { it.trim() }.filter { it.isNotEmpty() }.distinct().joinToString("\n").take(MAX_LENGTH)
        if (text.isEmpty()) return
        if (listening) channel?.invokeMethod("shared", text) else pending = text
    }

    private companion object {
        // iOS の共有拡張と同じ上限
        const val MAX_LENGTH = 2000
    }

    // 通知のチャンネル。id はサーバーが送る channelId (firebase/functions/src/notify.ts の CATEGORY) と同じ。
    // 種類ごとに分けておくと、端末の設定からも種類ごとに止められる。何度呼んでも、すでにあるものはそのまま
    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        listOf(
            "partner" to R.string.notification_channel_partner,
            "planReminder" to R.string.notification_channel_plan_reminder,
            "makeMemory" to R.string.notification_channel_make_memory,
            "specialDays" to R.string.notification_channel_special_days,
            "questions" to R.string.notification_channel_questions,
            "weekendIdea" to R.string.notification_channel_weekend_idea,
            "onThisDay" to R.string.notification_channel_on_this_day,
            "always" to R.string.notification_channel_always,
        ).forEach { (id, name) ->
            manager.createNotificationChannel(
                NotificationChannel(id, getString(name), NotificationManager.IMPORTANCE_DEFAULT),
            )
        }
    }
}
