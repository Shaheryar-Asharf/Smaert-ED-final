import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vibration/vibration.dart';

import '../services/api_service.dart';
import '../services/audio_recorder_service.dart';
import '../services/barge_in_service.dart';
import '../services/stt_service.dart';
import '../services/tts_service.dart';
import '../services/voice_upload_service.dart';
import '../services/wake_word_service.dart';

enum VoiceState { idle, wakeListening, listening, transcribing, thinking, speaking }

class VoiceProvider extends ChangeNotifier {
  VoiceProvider({ApiService? api}) : api = api ?? ApiService();

  final ApiService api;
  final SttService stt = SttService();
  final TtsService tts = TtsService();
  late final WakeWordService wake = WakeWordService(stt);
  final BargeInService bargeIn = BargeInService();
  final AudioRecorderService recorder = AudioRecorderService();
  final VoiceUploadService uploadPicker = VoiceUploadService();

  VoiceState _state = VoiceState.idle;
  VoiceState get state => _state;

  double _level = -60;
  double get level => _level;

  String _lastUserUtterance = '';
  String get lastUserUtterance => _lastUserUtterance;

  String? lastCaptureError;

  String _lastAssistant = '';
  String get lastAssistant => _lastAssistant;

  bool _wakeEnabled = true;
  bool get wakeEnabled => _wakeEnabled;
  set wakeEnabled(bool v) {
    _wakeEnabled = v;
    notifyListeners();
  }

  bool _autoBargeIn = false;
  bool get autoBargeIn => _autoBargeIn;
  set autoBargeIn(bool v) {
    _autoBargeIn = v;
    notifyListeners();
  }

  Future<void> Function()? onUserInterrupt;

  StreamSubscription<bool>? _ttsSub;
  StreamSubscription<void>? _bargeSub;

  Future<void> ensurePermissions() async {
    await Permission.microphone.request();
    await Permission.speech.request();
  }

  Future<bool> _ensureStoragePermission() async {
    if (!Platform.isAndroid) return true;
    if (await Permission.manageExternalStorage.isGranted) return true;
    if (await Permission.storage.isGranted) return true;

    await Permission.manageExternalStorage.request();
    if (await Permission.manageExternalStorage.isGranted) return true;

    await Permission.storage.request();
    return Permission.storage.isGranted;
  }

  Future<void> init() async {
    await ensurePermissions();
    await stt.init();
    await tts.init();

    _ttsSub = tts.speakingStream.listen((speaking) {
      if (speaking) {
        _setState(VoiceState.speaking);
        if (_autoBargeIn) bargeIn.start();
      } else if (_state == VoiceState.speaking) {
        bargeIn.stop();
        _setState(VoiceState.idle);
      }
    });

    _bargeSub = bargeIn.onInterrupt.listen((_) async {
      if (!_autoBargeIn) return;
      if (_state == VoiceState.speaking) {
        debugPrint('[Voice] barge-in detected — stopping TTS');
        await tts.stop();
        await Future.delayed(const Duration(milliseconds: 120));
        await onUserInterrupt?.call();
      }
    });
  }

  Future<void> startWakeWord() async {
    if (!_wakeEnabled) {
      _setState(VoiceState.idle);
      return;
    }
    _setState(VoiceState.wakeListening);
    await wake.start();
  }

  Future<void> stopWakeWord() async {
    await wake.stop();
  }

  Future<void> shutdown() async {
    await stopWakeWord();
    await tts.stop();
    await stt.cancel();
    await recorder.cancel();
    _setState(VoiceState.idle);
  }

  Future<String?> captureQuery() async {
    await wake.stop();
    await tts.stop();

    lastCaptureError = null;
    _setState(VoiceState.listening);

    await Future.delayed(const Duration(milliseconds: 500));

    final result = await recorder.recordUntilSilence(
      onLevel: (db) {
        _level = db;
        notifyListeners();
      },
      onStarted: () {
        _haptic(HapticFeedback.mediumImpact);
      },
    );

    if (result.bytes == null || result.bytes!.isEmpty) {
      debugPrint('[Voice] capture produced no audio bytes');
      _setState(VoiceState.idle);
      return null;
    }
    debugPrint('[Voice] captured ${result.bytes!.length} bytes (${result.mime})');

    _setState(VoiceState.transcribing);
    await _haptic(HapticFeedback.lightImpact);

    final tx = await api.transcribe(bytes: result.bytes!, mime: result.mime);
    lastCaptureError = tx.error;
    _lastUserUtterance = tx.text;
    debugPrint('[Voice] transcript="${tx.text}" error=${tx.error}');
    notifyListeners();
    return tx.text;
  }

  bool _turnInFlight = false;
  bool conversationMode = true;
  bool _endConversation = false;
  void endConversation() => _endConversation = true;

  static final RegExp _stopWords = RegExp(
    r"\b(stop|cancel|exit|quit|enough|goodbye|bye|that.?s all|that is all|"
    r"no thanks|no thank you|thank you|thanks|bas|bus|khatam|khatm|"
    r"shukriya|shukria|theek hai|thik hai)\b",
    caseSensitive: false,
  );

  Future<void> runTurn({
    required Future<String> Function(String userText) ask,
    required String Function(String reply) localeFor,
    bool triggeredByWake = false,
  }) async {
    if (_turnInFlight) {
      debugPrint('[Voice] runTurn re-entry blocked');
      return;
    }
    _turnInFlight = true;

    _endConversation = false;
    try {
      if (_state == VoiceState.speaking) await tts.stop();

      if (triggeredByWake) {
        _setState(VoiceState.speaking);
        await tts.speak('Yes, how can I help?', language: 'en-US');
        _setState(VoiceState.idle);
      }

      var firstCapture = true;
      var turns = 0;
      while (true) {
        final query = await captureQuery();

        if (query == null || query.trim().isEmpty) {
          if (firstCapture) {
            await _speakSystem(_noSpeechMessage());
          } else {
            await _haptic(HapticFeedback.lightImpact);
          }
          break;
        }
        firstCapture = false;

        final trimmed = query.trim();
        if (trimmed.split(RegExp(r'\s+')).length <= 3 &&
            _stopWords.hasMatch(trimmed.toLowerCase())) {
          await _speakSystem('Okay. Say Hi Smarted whenever you need me.');
          break;
        }

        _setState(VoiceState.thinking);
        final reply = await ask(trimmed);
        _lastAssistant = reply;

        await wake.stop();
        await stt.cancel();
        await recorder.cancel();

        await Future.delayed(const Duration(milliseconds: 700));

        await speakAnswer(reply, locale: localeFor(reply));

        await Future.delayed(const Duration(milliseconds: 1300));

        if (!conversationMode || _endConversation || ++turns >= 40) break;
      }
    } catch (e, st) {
      debugPrint('[Voice] runTurn failed: $e\n$st');
    } finally {
      try {
        await stt.cancel();
      } catch (_) {}
      try {
        await recorder.cancel();
      } catch (_) {}
      try {
        await wake.stop();
      } catch (_) {}
      _setState(VoiceState.idle);
      _turnInFlight = false;
      if (_wakeEnabled) {
        unawaited(startWakeWord());
      }
    }
  }

  Future<void> repeatLast({required String locale}) async {
    if (_lastAssistant.trim().isEmpty) {
      await _speakSystem('I have nothing to repeat yet.');
      return;
    }
    await speakAnswer(_lastAssistant, locale: locale);
  }

  Future<void> speakAnswer(String text, {required String locale}) async {
    if (text.trim().isEmpty) {
      debugPrint('[Voice] speakAnswer called with empty text — skipping');
      return;
    }
    _setState(VoiceState.speaking);
    try {
      await tts.speak(text, language: locale);
    } catch (e) {
      debugPrint('[Voice] TTS failed for locale $locale ($e) — retrying en-US');
      try {
        await tts.speak(text, language: 'en-US');
      } catch (e2) {
        debugPrint('[Voice] TTS en-US fallback also failed: $e2');
      }
    }
  }

  Future<void> _speakSystem(String text) async {
    await tts.speak(text, language: 'en-US');
  }

  String _noSpeechMessage() {
    switch (lastCaptureError) {
      case 'unreachable':
        return 'I cannot reach the tutor server. Please check that it is '
            'running and that your phone is on the same Wi-Fi as the computer, '
            'then tap the screen to try again.';
      case 'server':
        return 'The tutor server ran into a problem while listening. Please '
            'restart it and tap the screen to try again.';
      default:
        return 'I did not hear anything. When you feel the buzz, please start '
            'speaking. Tap the screen to try again.';
    }
  }

  Future<void> stopSpeaking() async {
    await tts.stop();
  }

  Future<void> runVoiceUpload({
    required Future<bool> Function(File file) uploadFile,
  }) async {
    if (_turnInFlight) {
      debugPrint('[Voice] runVoiceUpload blocked — turn in flight');
      return;
    }
    _turnInFlight = true;

    try {
      await wake.stop();
      if (_state == VoiceState.speaking) await tts.stop();

      if (!await _ensureStoragePermission()) {
        await speakAnswer(
          'I need permission to read the files on your phone before I can '
          'upload them. Please open your phone Settings, find SmartED, open '
          'Permissions, and allow All files access. Then tap upload again.',
          locale: 'en-US',
        );
        return;
      }

      await speakAnswer(
        'Looking for PDFs on your phone.',
        locale: 'en-US',
      );

      final pdfs = await uploadPicker.scanForPdfs();
      if (pdfs.isEmpty) {
        await speakAnswer(uploadPicker.describe(pdfs), locale: 'en-US');
        return;
      }

      _setState(VoiceState.speaking);
      await speakAnswer(uploadPicker.describe(pdfs), locale: 'en-US');

      await Future.delayed(const Duration(milliseconds: 600));

      final spoken = await captureQuery();
      if (spoken == null || spoken.trim().isEmpty) {
        await speakAnswer(
          'I did not catch a name. Tap upload to try again.',
          locale: 'en-US',
        );
        return;
      }

      final picked = uploadPicker.matchSpokenChoice(spoken, pdfs);
      if (picked == null) {
        await speakAnswer(
          'I could not match "$spoken" to any of the PDFs. '
          'Tap upload and try again, or use a clearer keyword.',
          locale: 'en-US',
        );
        return;
      }

      final filename = picked.path.split(Platform.pathSeparator).last;
      _setState(VoiceState.thinking);
      await speakAnswer('Uploading $filename now.', locale: 'en-US');

      final ok = await uploadFile(picked);
      await speakAnswer(
        ok
            ? '$filename uploaded. Your tutor is indexing it now and will be ready in a moment.'
            : 'Upload failed. Please check that the backend is running, then try again.',
        locale: 'en-US',
      );
    } catch (e, st) {
      debugPrint('[Voice] runVoiceUpload failed: $e\n$st');
      await speakAnswer(
        'Something went wrong while uploading. Please try again.',
        locale: 'en-US',
      );
    } finally {
      try {
        await stt.cancel();
      } catch (_) {}
      try {
        await recorder.cancel();
      } catch (_) {}
      _setState(VoiceState.idle);
      _turnInFlight = false;
      if (_wakeEnabled) {
        unawaited(startWakeWord());
      }
    }
  }

  Future<void> abortListening() async {
    await recorder.cancel();
    await stt.cancel();
    if (_state == VoiceState.listening || _state == VoiceState.transcribing) {
      _setState(VoiceState.idle);
    }
  }

  void setIdle() => _setState(VoiceState.idle);

  void _setState(VoiceState s) {
    if (_state == s) return;
    _state = s;
    notifyListeners();
  }

  Future<void> _haptic(Future<void> Function() fallback) async {
    try {
      final hasV = await Vibration.hasVibrator();
      if (hasV == true) {
        Vibration.vibrate(duration: 40);
        return;
      }
    } catch (_) {}
    await fallback();
  }

  @override
  void dispose() {
    _ttsSub?.cancel();
    _bargeSub?.cancel();
    stt.dispose();
    tts.dispose();
    wake.dispose();
    bargeIn.dispose();
    recorder.dispose();
    super.dispose();
  }
}
