import 'dart:async';
import 'package:flutter/material.dart';
import 'voice_assistant_service.dart';

/// Single shared voice engine for the whole app.
/// Only one page listens at a time — the topmost visible route.
class VoiceManager {
  VoiceManager._();
  static final VoiceManager instance = VoiceManager._();

  static final RouteObserver<ModalRoute<void>> routeObserver =
      RouteObserver<ModalRoute<void>>();

  final VoiceAssistantService service = VoiceAssistantService();

  bool _initialized = false;
  Object? _activeOwner;
  Future<void> Function(String command)? _onCommand;
  void Function()? _onStopped;
  void Function()? _tryListen;
  bool Function()? _isActive;

  Timer? _watchdog;

  Future<void> Function()? _helpCallback;
  Future<bool> Function(String command)? _commandInterceptor;

  final List<VoidCallback> _listeners = [];

  void addListener(VoidCallback listener) => _listeners.add(listener);

  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  void _notifyListeners() {
    for (final listener in List<VoidCallback>.from(_listeners)) {
      listener();
    }
  }

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    await service.initialize();
    _initialized = true;
  }

  /// Bind this page as the sole voice command receiver.
  void bindActive({
    required Object owner,
    required Future<void> Function(String command) onCommand,
    required void Function() onStopped,
    required void Function() tryListen,
    required bool Function() isActive,
  }) {
    _activeOwner = owner;
    _onCommand = onCommand;
    _onStopped = onStopped;
    _tryListen = tryListen;
    _isActive = isActive;

    service.onCommandRecognized = _dispatchCommand;
    service.onListeningStopped = _dispatchStopped;
    _startWatchdog();
  }

  void unbindActive(Object owner) {
    if (_activeOwner != owner) return;
    _activeOwner = null;
    _onCommand = null;
    _onStopped = null;
    _tryListen = null;
    _isActive = null;
    _watchdog?.cancel();
    _watchdog = null;
    service.onCommandRecognized = null;
    service.onListeningStopped = null;
  }

  void _dispatchCommand(String command) {
    if (_isActive?.call() != true) return;
    final handler = _onCommand;
    if (handler == null) return;
    handler(command);
  }

  void _dispatchStopped() {
    _notifyListeners();
    if (_isActive?.call() != true) return;
    _onStopped?.call();
  }

  void _startWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer.periodic(const Duration(seconds: 6), (_) {
      if (_isActive?.call() != true) return;
      if (_commandInterceptor != null) return;
      final svc = service;
      if (!svc.isListening && !svc.isSpeaking) {
        _tryListen?.call();
      }
    });
  }

  void registerHelpCallback(Future<void> Function() callback) {
    _helpCallback = callback;
  }

  void clearHelpCallback(Future<void> Function() callback) {
    if (_helpCallback == callback) _helpCallback = null;
  }

  Future<void> replayHelp() async {
    await _helpCallback?.call();
  }

  void setCommandInterceptor(
    Future<bool> Function(String command)? interceptor,
  ) {
    _commandInterceptor = interceptor;
  }

  Future<bool> interceptCommand(String command) async {
    if (_commandInterceptor == null) return false;
    return _commandInterceptor!(command);
  }

  void onListeningStateChanged() => _notifyListeners();
}
