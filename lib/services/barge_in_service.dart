import 'dart:async';

import 'package:flutter/foundation.dart';

/// Barge-in is intentionally disabled — the bot's own TTS was tripping the
/// mic meter and cutting answers mid-sentence. Users tap the screen to
/// interrupt instead. This stub keeps the VoiceProvider API unchanged.
class BargeInService {
  final _interruptCtrl = StreamController<void>.broadcast();
  Stream<void> get onInterrupt => _interruptCtrl.stream;

  Future<void> start() async {
    debugPrint('[BargeIn] disabled (tap screen to interrupt)');
  }

  Future<void> stop() async {}

  void dispose() {
    _interruptCtrl.close();
  }
}
