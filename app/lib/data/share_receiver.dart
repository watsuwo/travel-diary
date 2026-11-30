// 共有シート (Instagram・Google マップなどの「共有」) でアプリに届いた文を受け取る。
// iOS は共有拡張 (ios/ShareExtension) が com.watsuwo.odekake://share?text=… でアプリを開き、ShareReceiverPlugin が渡す。
// Android は MainActivity が ACTION_SEND を受けて渡す。どちらも同じチャンネルを使う。
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _channel = MethodChannel('com.watsuwo.odekake/share');

/// 共有された文の流れ。聞き始めたときに、起動のきっかけになった共有 (あれば) が最初に流れる。
/// ネイティブ側は、聞かれるまで届いた分を持っておく (ペアリングの前に共有されたら、ホームが出てから流れる)。
Stream<String> platformSharedTexts() {
  late final StreamController<String> out;
  out = StreamController<String>(
    onListen: () async {
      _channel.setMethodCallHandler((call) async {
        final text = call.arguments;
        if (call.method == 'shared' && text is String && text.isNotEmpty) {
          out.add(text);
        }
      });
      try {
        final first = await _channel.invokeMethod<String>('takeShared');
        if (first != null && first.isNotEmpty) out.add(first);
      } on MissingPluginException {
        // テストや、共有を受け取らない環境
      }
    },
    onCancel: () => _channel.setMethodCallHandler(null),
  );
  return out.stream;
}

/// 共有された文の流れを作る。テストでは差し替える。
final sharedTextsProvider = Provider<Stream<String> Function()>(
  (ref) => platformSharedTexts,
);
