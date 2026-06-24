import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../utils/speech_normalizer.dart';

class TtsService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  bool _isSpeaking = false;
  bool get isSpeaking => _isSpeaking;

  List<String> _available = const [];

  final StreamController<bool> _speakingCtrl =
      StreamController<bool>.broadcast();
  Stream<bool> get speakingStream => _speakingCtrl.stream;

  Future<void> init() async {
    if (_initialized) return;
    await _tts.awaitSpeakCompletion(true);
    await _tts.setSpeechRate(0.46);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);

    try {
      final raw = await _tts.getLanguages;
      if (raw is List) {
        _available = raw.map((e) => e.toString()).toList();
      }
    } catch (e) {
      debugPrint('[TTS] getLanguages failed: $e');
    }

    _tts.setStartHandler(() {
      _isSpeaking = true;
      _speakingCtrl.add(true);
    });
    _tts.setCompletionHandler(() {
      _isSpeaking = false;
      _speakingCtrl.add(false);
    });
    _tts.setCancelHandler(() {
      _isSpeaking = false;
      _speakingCtrl.add(false);
    });
    _tts.setErrorHandler((msg) {
      debugPrint('[TTS] error=$msg');
      _isSpeaking = false;
      _speakingCtrl.add(false);
    });
    _initialized = true;
  }

  List<String> _candidatesFor(String lang) {
    switch (lang) {
      case 'ur-PK':
      case 'ur-IN':
      case 'ur':
        return ['ur-PK', 'ur-IN', 'ur', 'hi-IN', 'ar-SA', 'ar', 'en-US'];
      case 'ar-SA':
      case 'ar':
        return ['ar-SA', 'ar', 'ar-EG', 'ur-PK', 'en-US'];
      case 'hi-IN':
      case 'hi':
        return ['hi-IN', 'hi', 'ur-PK', 'en-US'];
      case 'en-US':
      case 'en':
        return ['en-US', 'en-GB', 'en-IN', 'en'];
      default:
        return [lang, 'en-US'];
    }
  }

  Future<String> _setBestLanguage(String requested) async {
    for (final c in _candidatesFor(requested)) {
      if (_available.isNotEmpty &&
          !_available.any((a) => a.toLowerCase() == c.toLowerCase())) {
        continue;
      }
      try {
        final ok = await _tts.isLanguageAvailable(c);
        if (ok == true) {
          await _tts.setLanguage(c);
          return c;
        }
      } catch (_) {}
    }
    try {
      await _tts.setLanguage('en-US');
    } catch (_) {}
    return 'en-US';
  }

  Future<void> speak(String text, {String language = 'en-US'}) async {
    if (text.trim().isEmpty) return;
    await init();

    try {
      await _tts.stop();
    } catch (_) {}

    final picked = await _setBestLanguage(language);
    if (picked != language) {
      debugPrint('[TTS] requested=$language, using=$picked');
    }

    final cleaned = _stripMarkdown(SpeechNormalizer.normalize(text));
    await _tts.speak(cleaned);
  }

  Future<void> stop() async {
    if (_isSpeaking) {
      await _tts.stop();
      _isSpeaking = false;
      _speakingCtrl.add(false);
    }
  }

  String _stripMarkdown(String s) {
    return s
        .replaceAll(RegExp(r'`{1,3}[^`]*`{1,3}'), '')
        .replaceAll(RegExp(r'\*+'), '')
        .replaceAll(RegExp(r'_+'), '')
        .replaceAll(RegExp(r'#+\s*'), '')
        .replaceAll(RegExp(r'\[(.*?)\]\(.*?\)'), r'$1')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  void dispose() {
    _tts.stop();
    _speakingCtrl.close();
  }
}
