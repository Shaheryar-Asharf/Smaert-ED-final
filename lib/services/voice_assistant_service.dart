import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';

class VoiceAssistantService {
  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _stt = stt.SpeechToText();

  bool _initialized = false;
  bool _sttReady = false;
  bool _disposed = false;
  bool _isListening = false;
  bool _isSpeaking = false;
  bool _commandFired = false;
  String _lastPartial = '';

  // ONE lock that covers the entire start sequence
  // Set to true BEFORE the 500ms delay, cleared only if we abort
  bool _activeLock = false;

  Completer<void>? _speakCompleter;

  Function(String)? onCommandRecognized;
  VoidCallback? onListeningStopped;

  Function(String)? _onceCallback;

  bool _shouldKeepListening = true;

  bool get isListening => _isListening || _activeLock;
  bool get isSpeaking => _isSpeaking;
  bool get shouldKeepListening => _shouldKeepListening;

  Future<void> initialize() async {
    if (_initialized) return;

    final mic = await Permission.microphone.request();
    if (!mic.isGranted) throw Exception('Microphone permission denied');

    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.48);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    _tts.setCompletionHandler(_onTtsDone);
    _tts.setCancelHandler(_onTtsDone);
    _tts.setErrorHandler((_) => _onTtsDone());

    _sttReady = await _stt.initialize(
      onError: (e) {
        debugPrint('[STT] error: ${e.errorMsg}');
        if (_disposed) return;
        _endSession(usePartial: true);
      },
      onStatus: (s) {
        debugPrint('[STT] status: $s');
        if (_disposed) return;
        if (s == 'notListening' || s == 'done') {
          if (_commandFired) {
            _isListening = false;
            _commandFired = false;
            onListeningStopped?.call();
          } else {
            _endSession(usePartial: true);
          }
        }
      },
    );

    debugPrint('[STT] ready: $_sttReady');
    _initialized = true;
  }

  void _onTtsDone() {
    if (_disposed) return;
    _isSpeaking = false;
    final c = _speakCompleter;
    _speakCompleter = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  Future<void> speak(String text) async {
    if (_disposed || text.trim().isEmpty) return;
    if (_isListening || _activeLock) {
      await stopListening();
    }
    if (_isSpeaking) {
      await _tts.stop();
      await Future.delayed(const Duration(milliseconds: 100));
    }
    _isSpeaking = true;
    _speakCompleter = Completer<void>();
    await _tts.speak(text);
    await _speakCompleter!.future;
  }

  /// Short listen window between TTS utterances (e.g. slide playback controls).
  Future<String?> listenOnce({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    if (_disposed || !_sttReady || _isSpeaking) return null;

    await stopListening();

    final completer = Completer<String?>();
    Timer? timer;
    var done = false;

    void finish(String? cmd) {
      if (done) return;
      done = true;
      timer?.cancel();
      _onceCallback = null;
      if (!completer.isCompleted) completer.complete(cmd);
    }

    _onceCallback = (cmd) => finish(cmd);
    timer = Timer(timeout, () => finish(null));

    await startListening();
    final result = await completer.future;
    await stopListening();
    return (result == null || result.trim().isEmpty) ? null : result.trim();
  }

  Future<void> stopSpeaking() async {
    if (_disposed) return;
    if (!_isSpeaking) return;
    await _tts.stop();
    _onTtsDone();
  }

  /// Stop all voice activity — used when leaving a page mid-playback.
  Future<void> stopAll() async {
    await stopListening();
    await stopSpeaking();
  }

  Future<void> startListening() async {
    if (_disposed) return;
    if (_isSpeaking) return;
    if (_isListening) return;
    if (_activeLock) return; // already starting or listening — hard stop
    if (!_sttReady) return;

    // Acquire lock immediately — any subsequent call will be rejected
    _activeLock = true;
    _lastPartial = '';
    _commandFired = false;

    try {
      await _stt.stop();
    } catch (_) {}
    await Future.delayed(const Duration(milliseconds: 500));

    if (_disposed || _isSpeaking) {
      _activeLock = false;
      return;
    }

    _isListening = true;
    // Keep _activeLock = true so isListening getter returns true
    // even during the async listen() call below

    debugPrint('[STT] session started');

    await _stt.listen(
      onResult: (result) {
        if (_disposed) return;
        if (result.recognizedWords.trim().isNotEmpty) {
          _lastPartial = result.recognizedWords;
        }
        debugPrint('[STT] result: "${result.recognizedWords}" '
            'final=${result.finalResult}');

        if (result.finalResult && !_commandFired) {
          _commandFired = true;
          _isListening = false;
          _activeLock = false;
          final cmd = result.recognizedWords.toLowerCase().trim();
          _lastPartial = '';
          if (cmd.isNotEmpty) {
            if (_onceCallback != null) {
              _onceCallback!(cmd);
            } else {
              onCommandRecognized?.call(cmd);
            }
          } else {
            _commandFired = false;
            onListeningStopped?.call();
          }
        }
      },
      listenFor: const Duration(minutes: 2),
      pauseFor: const Duration(seconds: 5),
      partialResults: true,
      cancelOnError: false,
      listenMode: stt.ListenMode.dictation,
    );

    // _activeLock is cleared when finalResult fires or _endSession is called
  }

  void _endSession({required bool usePartial}) {
    if (!_isListening && !_activeLock) return;
    final toFire = usePartial ? _lastPartial.trim() : '';
    _isListening = false;
    _activeLock = false;
    _commandFired = false;
    _lastPartial = '';
    if (toFire.isNotEmpty) {
      if (_onceCallback != null) {
        _onceCallback!(toFire);
      } else {
        onCommandRecognized?.call(toFire);
      }
    } else {
      onListeningStopped?.call();
    }
  }

  Future<void> stopListening() async {
    _isListening = false;
    _activeLock = false;
    _commandFired = false;
    _lastPartial = '';
    _onceCallback = null;
    try {
      await _stt.stop();
    } catch (_) {}
  }

  void setKeepListening(bool keepListening) {
    _shouldKeepListening = keepListening;
    if (!keepListening) {
      unawaited(stopListening());
    }
  }

  Future<void> setLanguage(String lang) async {
    await _tts.setLanguage(lang);
    if (lang.startsWith('ur') || lang.startsWith('ar')) {
      await _tts.setSpeechRate(0.42);
      await _tts.setPitch(0.95);
    } else {
      await _tts.setSpeechRate(0.48);
      await _tts.setPitch(1.0);
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    onCommandRecognized = null;
    onListeningStopped = null;
    _onTtsDone();
    try {
      await _stt.stop();
    } catch (_) {}
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
