import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import '../tracking/audio_session_release.dart' show audioChannel;

/// Whether the clips may speak: on Android only while the ringer is normal
/// (silent and vibrate mode keep them quiet, like the countdown, #81); iOS
/// plays either way. A channel that fails counts as normal.
Future<bool> isRingerNormal({
  MethodChannel channel = audioChannel,
  bool? isIos,
}) async {
  if (isIos ?? Platform.isIOS) return true;
  try {
    return await channel.invokeMethod<bool>('isRingerNormal') ?? true;
  } catch (_) {
    return true;
  }
}
