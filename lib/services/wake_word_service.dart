import 'dart:async';

import 'package:flutter/foundation.dart';

import 'stt_service.dart';

enum WakeIntent { chat, upload }

class WakeEvent {
  const WakeEvent({required this.intent, required this.heard, this.utterance});
  final WakeIntent intent;
  final String heard;
  final String? utterance;
}

class WakeWordService {
  WakeWordService(this._stt);
  final SttService _stt;

  static const List<String> _phrases = [
    'hi smarted', 'hey smarted', 'hello smarted',
    'hi smart', 'hey smart', 'hi smarter', 'hi smartie',
    'hi smart it', 'hey smart it',
    'hi smart ed', 'hi smart e d',
    'hi smart id', 'hey smart id', 'smart id',
    'hi smart idea', 'hey smart idea', 'smart idea',
    'hi smart aid', 'smart aid', 'hi smart aided',
    'hi smarter d', 'smarter d',
    'high smarted', 'high smart', 'high smart it',
    'smart it', 'smart ed', 'smart e d',
    'smarted',
  ];

  static const List<String> _uploadPhrases = [
    'upload pdf', 'upload p d f', 'upload the pdf', 'upload a pdf',
    'pdf upload', 'p d f upload',
    'add pdf', 'add a pdf', 'add p d f',
    'attach pdf', 'attach a pdf', 'attach p d f',
    'upload notes', 'upload my notes', 'upload my pdf', 'upload notes pdf',
  ];

  static final RegExp _salutation = RegExp(
    r'\b(hi|hey|hello|high|ok|okay|yo)\b',
    caseSensitive: false,
  );
  static final RegExp _smart = RegExp(
    r'\bsmart\w{0,4}\b',
    caseSensitive: false,
  );

  static final RegExp _uploadVerb = RegExp(
    r'\b(upload|add|attach|send|put|share)\b',
    caseSensitive: false,
  );
  static final RegExp _pdfToken = RegExp(
    r'\b(pdf|p\s*d\s*f|notes|document|file)\b',
    caseSensitive: false,
  );

  bool _running = false;
  bool _arming = false;
  DateTime _lastFire = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastArm = DateTime.fromMillisecondsSinceEpoch(0);
  StreamSubscription<String>? _partialSub;
  StreamSubscription<String>? _finalSub;
  StreamSubscription<String>? _statusSub;
  StreamSubscription<String>? _errorSub;
  Timer? _rearmTimer;
  Timer? _watchdog;

  static const Duration _minArmGap = Duration(milliseconds: 900);

  final StreamController<WakeEvent> _wakeCtrl =
      StreamController<WakeEvent>.broadcast();

  Stream<void> get onWake =>
      _wakeCtrl.stream.where((e) => e.intent == WakeIntent.chat);

  Stream<WakeEvent> get onWakeIntent => _wakeCtrl.stream;

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _partialSub = _stt.partial.listen(_check);
    _finalSub = _stt.finalResult.listen(_check);
    _statusSub = _stt.status.listen(_onStatus);
    _errorSub = _stt.errors.listen(_onError);
    _startWatchdog();
    await _arm();
  }

  Future<void> stop() async {
    _running = false;
    _rearmTimer?.cancel();
    _watchdog?.cancel();
    _rearmTimer = null;
    _watchdog = null;
    await _partialSub?.cancel();
    await _finalSub?.cancel();
    await _statusSub?.cancel();
    await _errorSub?.cancel();
    _partialSub = null;
    _finalSub = null;
    _statusSub = null;
    _errorSub = null;
    await _stt.stop();
  }

  Future<void> _arm() async {
    if (!_running || _arming) return;
    _arming = true;
    try {
      final since = DateTime.now().difference(_lastArm);
      if (since < _minArmGap) {
        await Future.delayed(_minArmGap - since);
      }
      if (!_running) return;
      _lastArm = DateTime.now();
      await _stt.listen(
        localeId: 'en-US',
        listenFor: const Duration(seconds: 55),
        pauseFor: const Duration(seconds: 12),
        partialResults: true,
        cancelOnError: false,
      );
    } catch (e) {
      debugPrint('[Wake] arm err=$e');
      _scheduleRearm(const Duration(seconds: 1));
    } finally {
      _arming = false;
    }
  }

  void _onStatus(String s) {
    if (!_running || _arming) return;
    if (s == 'notListening' || s == 'done') {
      _scheduleRearm(const Duration(milliseconds: 250));
    }
  }

  void _onError(String _) {
    if (!_running || _arming) return;
    _scheduleRearm(const Duration(milliseconds: 600));
  }

  void _scheduleRearm(Duration delay) {
    if (!_running) return;
    _rearmTimer?.cancel();
    _rearmTimer = Timer(delay, () {
      if (_running) unawaited(_arm());
    });
  }

  void _startWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_running || _arming) return;
      if (!_stt.isListening &&
          DateTime.now().difference(_lastArm) > const Duration(seconds: 2)) {
        debugPrint('[Wake] watchdog reviving recognizer');
        unawaited(_arm());
      }
    });
  }

  void _check(String text) {
    if (!_running) return;
    final now = DateTime.now();
    if (now.difference(_lastFire) < const Duration(seconds: 2)) return;

    final lower = text.toLowerCase();

    for (final p in _uploadPhrases) {
      if (lower.contains(p)) {
        _fire(text, WakeIntent.upload, 'phrase=$p');
        return;
      }
    }
    if (_uploadVerb.hasMatch(lower) && _pdfToken.hasMatch(lower)) {
      _fire(text, WakeIntent.upload, 'fuzzy-upload');
      return;
    }

    for (final p in _phrases) {
      if (lower.contains(p)) {
        _fire(text, WakeIntent.chat, 'phrase=$p');
        return;
      }
    }

    if (_salutation.hasMatch(lower) && _smart.hasMatch(lower)) {
      _fire(text, WakeIntent.chat, 'fuzzy');
      return;
    }
  }

  void _fire(String text, WakeIntent intent, String reason) {
    _lastFire = DateTime.now();
    debugPrint('[Wake] triggered intent=$intent ($reason) on "$text"');
    _wakeCtrl.add(WakeEvent(intent: intent, heard: reason, utterance: text));
  }

  void dispose() {
    _running = false;
    _rearmTimer?.cancel();
    _watchdog?.cancel();
    _wakeCtrl.close();
    _partialSub?.cancel();
    _finalSub?.cancel();
    _statusSub?.cancel();
    _errorSub?.cancel();
  }
}
