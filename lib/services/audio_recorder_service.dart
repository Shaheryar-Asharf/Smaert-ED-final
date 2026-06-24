import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class AudioRecorderService {
  final AudioRecorder _rec = AudioRecorder();
  StreamSubscription<Amplitude>? _ampSub;

  static const Duration _silenceTimeout = Duration(milliseconds: 2000);
  static const Duration _maxDuration = Duration(seconds: 30);
  static const Duration _minSpeechDuration = Duration(milliseconds: 1500);
  static const Duration _noSpeechTimeout = Duration(seconds: 9);
  static const double _silenceDb = -50.0;

  Completer<void>? _externalStop;

  Future<bool> hasPermission() => _rec.hasPermission();

  Future<({Uint8List? bytes, String mime})> recordUntilSilence({
    void Function(double dbfs)? onLevel,
    void Function()? onStarted,
  }) async {
    if (!await hasPermission()) {
      debugPrint('[Rec] mic permission denied');
      return (bytes: null, mime: 'audio/m4a');
    }

    const encoder = kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc;
    const mime = kIsWeb ? 'audio/webm' : 'audio/m4a';
    const ext = kIsWeb ? 'webm' : 'm4a';

    final config = RecordConfig(
      encoder: encoder,
      bitRate: 96000,
      sampleRate: 16000,
      numChannels: 1,
    );

    String filePath;
    if (kIsWeb) {
      filePath = 'audio.$ext';
    } else {
      final dir = await getTemporaryDirectory();
      filePath =
          '${dir.path}/smarted_${DateTime.now().millisecondsSinceEpoch}.$ext';
    }

    try {
      await _rec.start(config, path: filePath);
      onStarted?.call();
    } catch (e) {
      debugPrint('[Rec] start failed: $e');
      return (bytes: null, mime: mime);
    }

    _externalStop = Completer<void>();
    final startedAt = DateTime.now();
    DateTime? lastLoudAt;
    final stopByVad = Completer<void>();

    _ampSub?.cancel();
    _ampSub = _rec
        .onAmplitudeChanged(const Duration(milliseconds: 200))
        .listen((amp) {
      onLevel?.call(amp.current);
      final now = DateTime.now();
      final elapsed = now.difference(startedAt);

      if (amp.current > _silenceDb) {
        lastLoudAt = now;
      }

      if (elapsed > _maxDuration && !stopByVad.isCompleted) {
        debugPrint('[Rec] hit max duration');
        stopByVad.complete();
        return;
      }

      if (lastLoudAt == null &&
          elapsed > _noSpeechTimeout &&
          !stopByVad.isCompleted) {
        debugPrint('[Rec] no speech in opening window, stopping');
        stopByVad.complete();
        return;
      }

      if (lastLoudAt != null &&
          elapsed > _minSpeechDuration &&
          now.difference(lastLoudAt!) > _silenceTimeout &&
          !stopByVad.isCompleted) {
        debugPrint('[Rec] silence detected, stopping');
        stopByVad.complete();
      }
    });

    await Future.any([
      stopByVad.future,
      _externalStop!.future,
    ]);

    await _ampSub?.cancel();
    _ampSub = null;
    String? savedPath;
    try {
      savedPath = await _rec.stop();
    } catch (e) {
      debugPrint('[Rec] stop err: $e');
    }

    final readPath = savedPath ?? filePath;
    if (kIsWeb) {
      try {
        final bytes = await _readWebBlob(readPath);
        return (bytes: bytes, mime: mime);
      } catch (_) {
        return (bytes: null, mime: mime);
      }
    }

    try {
      final f = File(readPath);
      if (!await f.exists()) {
        debugPrint('[Rec] file missing at $readPath');
        return (bytes: null, mime: mime);
      }
      final bytes = await f.readAsBytes();
      try {
        await f.delete();
      } catch (_) {}
      debugPrint('[Rec] recorded ${bytes.length} bytes to $readPath');
      return (bytes: bytes, mime: mime);
    } catch (e) {
      debugPrint('[Rec] read err: $e');
      return (bytes: null, mime: mime);
    }
  }

  void stopNow() {
    if (_externalStop != null && !_externalStop!.isCompleted) {
      _externalStop!.complete();
    }
  }

  Future<void> cancel() async {
    await _ampSub?.cancel();
    _ampSub = null;
    if (_externalStop != null && !_externalStop!.isCompleted) {
      _externalStop!.complete();
    }
    if (await _rec.isRecording()) {
      try {
        await _rec.cancel();
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    await cancel();
    await _rec.dispose();
  }

  Future<Uint8List?> _readWebBlob(String url) async {
    return null;
  }
}
