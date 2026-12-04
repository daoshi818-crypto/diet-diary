import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:opennutritracker/core/utils/widget/calorie_widget_snapshot.dart';

/// Pushes the current day's [CalorieWidgetSnapshot] to the vivo WATCH GT
/// BlueOS watchface via the Android `VivoWatchRpcBridge` MethodChannel.
class VivoWatchSyncService {
  static const _channel = MethodChannel('com.opennutritracker/vivo_watch_rpc');

  VivoWatchSyncService._();
  static final VivoWatchSyncService instance = VivoWatchSyncService._();

  Future<void> syncSnapshot(CalorieWidgetSnapshot? snapshot) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      if (snapshot == null) {
        await _channel.invokeMethod<bool>('clearDietSnapshot');
      } else {
        final payload = jsonEncode(snapshot.toJson());
        await _channel.invokeMethod<bool>('pushDietSnapshot', {'json': payload});
      }
    } on MissingPluginException {
      // Safe no-op under tests or platforms without the Android bridge.
    } on PlatformException {
      // Never block home-screen rendering or widget writes if watch RPC fails.
    }
  }
}
