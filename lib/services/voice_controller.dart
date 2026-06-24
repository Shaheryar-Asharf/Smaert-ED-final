import 'dart:async';
import 'voice_assistant_service.dart';

/// Thin wrapper used by pages that manage voice manually
/// (i.e. without [VoiceAssistantMixin]).
class VoiceController {
  final VoiceAssistantService _service = VoiceAssistantService();

  bool _keepListening = true;

  Function(String)? onCommand;
  void Function()? onListeningStart;
  void Function()? onListeningStop;

  String? _lastCommand;
  DateTime? _lastTime;

  Future<void> init() async {
    await _service.initialize();
    _service.onCommandRecognized = (cmd) {
      if (_isDuplicate(cmd)) return;
      onCommand?.call(cmd);
    };
    await startListening();
  }

  Future<void> speak(String text) async {
    if (_service.isListening) {
      await _service.stopListening();
      onListeningStop?.call();
    }
    await _service.speak(text);
    _restartListening();
  }

  Future<void> startListening() async {
    if (_service.isListening || _service.isSpeaking) return;
    onListeningStart?.call();
    await _service.startListening();
  }

  Future<void> stopListening() async {
    await _service.stopListening();
    onListeningStop?.call();
  }

  void _restartListening() {
    if (!_keepListening) return;
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!_service.isListening && !_service.isSpeaking) startListening();
    });
  }

  bool _isDuplicate(String cmd) {
    final now = DateTime.now();
    if (_lastCommand == cmd &&
        _lastTime != null &&
        now.difference(_lastTime!) < const Duration(seconds: 2)) {
      return true;
    }
    _lastCommand = cmd;
    _lastTime = now;
    return false;
  }

  void dispose() {
    _keepListening = false;
    _service.dispose();
  }
}
