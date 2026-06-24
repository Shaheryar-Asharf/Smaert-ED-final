import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class SttService {
  final SpeechToText _stt = SpeechToText();
  bool _available = false;
  bool get isListening => _stt.isListening;

  final StreamController<String> _partialCtrl =
      StreamController<String>.broadcast();
  final StreamController<String> _finalCtrl =
      StreamController<String>.broadcast();
  final StreamController<double> _levelCtrl =
      StreamController<double>.broadcast();
  final StreamController<String> _statusCtrl =
      StreamController<String>.broadcast();
  final StreamController<String> _errorCtrl =
      StreamController<String>.broadcast();

  Stream<String> get partial => _partialCtrl.stream;
  Stream<String> get finalResult => _finalCtrl.stream;
  Stream<double> get soundLevel => _levelCtrl.stream;
  Stream<String> get status => _statusCtrl.stream;
  Stream<String> get errors => _errorCtrl.stream;

  Future<bool> init() async {
    _available = await _stt.initialize(
      onStatus: (s) {
        debugPrint('[STT] status=$s');
        if (!_statusCtrl.isClosed) _statusCtrl.add(s);
      },
      onError: (e) {
        debugPrint('[STT] error=${e.errorMsg}');
        if (!_errorCtrl.isClosed) _errorCtrl.add(e.errorMsg);
      },
      debugLogging: false,
    );
    return _available;
  }

  Future<List<LocaleName>> locales() => _stt.locales();

  Future<void> listen({
    String localeId = 'en-US',
    Duration listenFor = const Duration(seconds: 30),
    Duration pauseFor = const Duration(seconds: 3),
    bool partialResults = true,
    bool cancelOnError = true,
  }) async {
    if (!_available) await init();
    if (_stt.isListening) await _stt.stop();
    await _stt.listen(
      onResult: _onResult,
      localeId: localeId,
      listenFor: listenFor,
      pauseFor: pauseFor,
      onSoundLevelChange: (level) => _levelCtrl.add(level),
      listenOptions: SpeechListenOptions(
        partialResults: partialResults,
        cancelOnError: cancelOnError,
        listenMode: ListenMode.dictation,
      ),
    );
  }

  void _onResult(SpeechRecognitionResult result) {
    final text = result.recognizedWords;
    if (text.isEmpty) return;
    if (result.finalResult) {
      _finalCtrl.add(text);
    } else {
      _partialCtrl.add(text);
    }
  }

  Future<void> stop() async {
    if (_stt.isListening) await _stt.stop();
  }

  Future<void> cancel() async {
    if (_stt.isListening) await _stt.cancel();
  }

  void dispose() {
    _partialCtrl.close();
    _finalCtrl.close();
    _levelCtrl.close();
    _statusCtrl.close();
    _errorCtrl.close();
  }
}
