import 'dart:async';
import 'package:flutter/material.dart';
import 'voice_assistant_service.dart';
import 'voice_command_parser.dart';

/// Drop-in mixin for any StatefulWidget page that needs always-on voice.
/// Add [RouteAware] to your State class declaration alongside this mixin.
mixin VoiceAssistantMixin<T extends StatefulWidget> on State<T> {
  final VoiceAssistantService voiceService = VoiceAssistantService();

  bool voiceInitialized = false;
  String? _lastCmd;
  DateTime? _lastCmdTime;
  bool _handling = false;
  Timer? _watchdog;

  // ── Boot ──────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      await voiceService.initialize();
    } catch (e) {
      debugPrint('[VoiceMixin] init error: $e');
      return;
    }

    voiceService.onCommandRecognized = _onCommand;
    voiceService.onListeningStopped = _onStopped;

    if (!mounted) return;
    setState(() => voiceInitialized = true);

    // Speak welcome then start mic
    await readPageContent();
    _tryListen();

    // Watchdog: restart mic every 4 s if it died silently
    _watchdog = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      if (!voiceService.isListening && !voiceService.isSpeaking && !_handling) {
        debugPrint('[VoiceMixin] watchdog restart');
        _tryListen();
      }
    });
  }

  // ── Listen helpers ────────────────────────────────────────────────────────

  void _onStopped() {
    if (!mounted) return;
    _tryListen();
  }

  void _tryListen() {
    if (!mounted) return;
    if (_handling) return;
    if (voiceService.isSpeaking) return;
    if (voiceService.isListening) return;
    voiceService.startListening();
  }

  /// Poll until TTS done, then start mic.
  void _waitThenListen() {
    if (!mounted) return;
    if (!voiceService.isSpeaking) {
      _tryListen();
      return;
    }
    Timer(const Duration(milliseconds: 150), _waitThenListen);
  }

  // ── Command handler ───────────────────────────────────────────────────────

  Future<void> _onCommand(String command) async {
    if (!mounted) return;

    // Drop if TTS is playing — mic picked up speaker audio
    if (voiceService.isSpeaking) {
      debugPrint('[VoiceMixin] dropped TTS echo: "$command"');
      _waitThenListen();
      return;
    }

    // Drop if already handling
    if (_handling) {
      debugPrint('[VoiceMixin] dropped (busy): "$command"');
      return;
    }

    // Drop duplicate within 2 s
    final now = DateTime.now();
    if (_lastCmd == command &&
        _lastCmdTime != null &&
        now.difference(_lastCmdTime!) < const Duration(seconds: 2)) {
      debugPrint('[VoiceMixin] dropped duplicate: "$command"');
      _tryListen();
      return;
    }
    _lastCmd = command;
    _lastCmdTime = now;

    _handling = true;
    debugPrint('[VoiceMixin] handling: "$command"');

    try {
      if (VoiceCommandParser.isBackCommand(command)) {
        await voiceService.speak('Going back.');
        _handling = false;
        if (mounted) Navigator.pop(context);
        return; // new page boots its own voice
      }
      await handlePageSpecificCommand(command);
    } catch (e) {
      debugPrint('[VoiceMixin] error: $e');
    }

    _handling = false;
    _waitThenListen();
  }

  // ── Page hooks — override in each page ────────────────────────────────────

  Future<void> readPageContent() async {
    await voiceService.speak('You are on this page.');
  }

  Future<void> handlePageSpecificCommand(String command) async {
    // silent default — unknown commands restart mic quietly
  }

  Future<void> readNavigation(String destination) async {
    await voiceService.speak('Navigating to $destination.');
  }

  Future<void> readAction(String action) async {
    await voiceService.speak(action);
  }

  // ── Dispose ───────────────────────────────────────────────────────────────

  @override
  void dispose() {
    _watchdog?.cancel();
    voiceService.dispose();
    super.dispose();
  }
}
