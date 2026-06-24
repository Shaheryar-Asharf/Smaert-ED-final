import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:path_provider/path_provider.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/voice_assistant_mixin.dart';
import '../services/api4ai_service.dart';
import '../services/ocr_mode_service.dart';

class LiveOCRCameraPage extends StatefulWidget {
  final OCRMode mode;
  const LiveOCRCameraPage({super.key, this.mode = OCRMode.auto});

  @override
  State<LiveOCRCameraPage> createState() => _LiveOCRCameraPageState();
}

class _LiveOCRCameraPageState extends State<LiveOCRCameraPage>
    with VoiceAssistantMixin {
  CameraController? _cam;
  final TextRecognizer _recognizer =
      TextRecognizer(script: TextRecognitionScript.latin);

  bool _cameraReady = false;
  bool _isCapturing = false;
  bool _isProcessing = false;

  Timer? _analysisTimer;
  Timer? _reAnnounceTimer;
  DateTime _lastGuidanceAt =
      DateTime.now().subtract(const Duration(seconds: 10));
  String _lastGuidance = '';

  String _status = 'Initializing camera...';
  String _extractedText = '';

  int _stableCounter = 0;
  bool _readyToCapture = false;
  bool _textDetected = false;
  bool _imageClear = false;
  bool _hasAnnouncedReady = false;
  bool _analysisPaused = false;
  bool _waitingForCapture = false;
  bool _waitingPostOCR = false;

  int _urduStep = 0;
  int _urduCount = 0;

  OCRMode _detectedMode = OCRMode.auto;
  FrameStatus _frameStatus = FrameStatus.idle;

  static const double _wPct = 0.85;
  static const double _hPct = 0.45;
  static const double _tPct = 0.05;
  static const double _tol = 80.0;

  bool get _isUrdu => widget.mode == OCRMode.urdu;

  // ── Voice ──────────────────────────────────────────────────────────────────

  @override
  Future<void> readPageContent() async {
    await voiceService.speak('Camera ready. Point at a document with text. '
        'Say capture when ready.');
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    final c = command.toLowerCase().trim();

    // Post-OCR flow
    if (_waitingPostOCR) {
      if (c.contains('read again') ||
          c.contains('repeat') ||
          c.contains('again')) {
        _waitingPostOCR = false;
        await _readExtracted();
        return;
      }
      if (c.contains('save')) {
        _waitingPostOCR = false;
        await _saveText();
        return;
      }
      if (c.contains('no') || c.contains('cancel') || c.contains('done')) {
        _waitingPostOCR = false;
        await voiceService.speak('Okay. You can scan another document.');
        _restart();
        return;
      }
      await voiceService.speak('Say read again, save it, or no to cancel.');
      return;
    }

    // Capture command
    if (_isCaptureWord(c)) {
      _reAnnounceTimer?.cancel();
      _waitingForCapture = false;
      if (_readyToCapture) {
        await _capture();
      } else {
        await voiceService.speak('Please position the document first.');
      }
      return;
    }

    if (c.contains('back') || c.contains('exit')) {
      if (mounted) Navigator.pop(context);
      return;
    }
  }

  bool _isCaptureWord(String c) {
    const kws = [
      'capture',
      'scan',
      'take',
      'snap',
      'click',
      'photo',
      'picture',
      'go',
      'shoot',
      'now',
      'ok',
      'okay'
    ];
    return kws.any((k) => c.contains(k));
  }

  // ── Camera ────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cams = await availableCameras();
      _cam = CameraController(cams.first, ResolutionPreset.high,
          enableAudio: false);
      await _cam!.initialize();
      await _cam!.setFocusMode(FocusMode.auto);
      await _cam!.setExposureMode(ExposureMode.auto);
      if (!mounted) return;
      setState(() {
        _cameraReady = true;
        _status = 'Point camera at document';
        _frameStatus = FrameStatus.idle;
      });
      _startAnalysis();
    } catch (e) {
      setState(() => _status = 'Camera initialization failed');
      await voiceService.speak('Camera failed to initialize.');
    }
  }

  void _startAnalysis() {
    _analysisTimer =
        Timer.periodic(const Duration(milliseconds: 800), (_) async {
      if (_isProcessing || _isCapturing || _analysisPaused || !mounted) return;
      _isProcessing = true;
      try {
        final img = await _cam!.takePicture();
        final input = InputImage.fromFilePath(img.path);
        final result = await _recognizer.processImage(input);
        final file = File(img.path);
        if (_isUrdu) {
          await _analyzeUrdu(result, file);
        } else {
          await _analyzeEnglish(result, file);
        }
        try {
          await file.delete();
        } catch (_) {}
      } catch (_) {}
      _isProcessing = false;
    });
  }

  Future<void> _analyzeUrdu(RecognizedText text, File file) async {
    if (!mounted) return;
    final hasContent = text.blocks.isNotEmpty ||
        text.text.trim().isNotEmpty ||
        (await file.length()) > 100000;

    if (!hasContent) {
      _resetReady();
      _updateStatus('❌ No image detected', FrameStatus.noText);
      await _guide('No image detected. Point camera at a document.');
      return;
    }

    _urduCount++;
    _textDetected = true;
    if (_urduCount <= 3) {
      final guides = [
        ('Move phone slightly left.', '← Adjust', FrameStatus.adjusting),
        ('Move phone slightly right.', 'Adjust →', FrameStatus.adjusting),
        ('Hold phone steady.', '📷 Hold Steady', FrameStatus.detecting),
      ];
      final g = guides[_urduStep % 3];
      _urduStep++;
      _readyToCapture = false;
      _updateStatus(g.$2, g.$3);
      await _guide(g.$1);
    } else {
      _readyToCapture = true;
      _imageClear = true;
      _updateStatus('✓ Ready to Capture', FrameStatus.ready);
      if (!_hasAnnouncedReady) {
        _hasAnnouncedReady = true;
        await _announceReady();
      }
    }
  }

  Future<void> _analyzeEnglish(RecognizedText text, File file) async {
    if (!mounted) return;
    if (text.text.trim().isEmpty) {
      _resetReady();
      _updateStatus('❌ No text detected', FrameStatus.noText);
      await _guide('No text visible. Point camera at a document.');
      return;
    }

    _textDetected = true;
    final block = text.blocks.reduce((a, b) =>
        a.boundingBox.width * a.boundingBox.height >
                b.boundingBox.width * b.boundingBox.height
            ? a
            : b);
    final r = block.boundingBox;
    const iW = 1080.0, iH = 1920.0;
    final fL = iW * (1 - _wPct) / 2;
    final fR = iW * (1 + _wPct) / 2;
    final fT = iH * _tPct;
    final fB = fT + iH * _hPct;
    final fcX = iW / 2, fcY = (fT + fB) / 2;
    final cx = r.center.dx, cy = r.center.dy;

    final iL = cx - r.width / 2, iR = cx + r.width / 2;
    final iT = cy - r.height / 2, iB = cy + r.height / 2;
    final xL = iL > fL ? iL : fL;
    final xR = iR < fR ? iR : fR;
    final xT = iT > fT ? iT : fT;
    final xB = iB < fB ? iB : fB;
    double area = 0;
    if (xR > xL && xB > xT) area = (xR - xL) * (xB - xT);
    final blockArea = r.width * r.height;
    final inside = blockArea > 0 ? (area / blockArea) * 100 : 0.0;
    final conf = _confidence(text, blockArea, iW * iH);
    final clear = text.text.length >= 5;
    _imageClear = clear;

    if (inside >= 80 && clear && conf >= 50) {
      _stableCounter++;
      if (_stableCounter >= 2) {
        _readyToCapture = true;
        _updateStatus('✓ Ready to Capture', FrameStatus.ready);
        if (!_hasAnnouncedReady) {
          _hasAnnouncedReady = true;
          await _announceReady();
        }
        return;
      }
      _updateStatus('Hold still...', FrameStatus.detecting);
      return;
    }

    if (_readyToCapture) _resetReady();
    _stableCounter = 0;

    String msg = '', display = '';
    FrameStatus fs = FrameStatus.adjusting;
    final dX = cx - fcX, dY = cy - fcY;

    if (inside < 50) {
      if (dX.abs() > dY.abs()) {
        if (dX < -_tol) {
          msg = 'Text is left. Move phone left.';
          display = '← Move Left';
          fs = FrameStatus.outOfFrame;
        } else if (dX > _tol) {
          msg = 'Text is right. Move phone right.';
          display = 'Move Right →';
          fs = FrameStatus.outOfFrame;
        }
      } else {
        if (dY < -_tol) {
          msg = 'Text is above. Move up.';
          display = '↑ Move Up';
          fs = FrameStatus.outOfFrame;
        } else if (dY > _tol) {
          msg = 'Text is below. Move down.';
          display = '↓ Move Down';
          fs = FrameStatus.outOfFrame;
        }
      }
    } else if (dX.abs() > _tol) {
      msg = dX < 0 ? 'Move phone slightly left.' : 'Move phone slightly right.';
      display = dX < 0 ? '← Slight Left' : 'Slight Right →';
    } else if (dY.abs() > _tol) {
      msg = dY < 0 ? 'Move phone slightly up.' : 'Move phone slightly down.';
      display = dY < 0 ? '↑ Slight Up' : 'Slight Down ↓';
    } else if (r.width < iW * 0.25) {
      msg = 'Move phone closer.';
      display = '📏 Move Closer';
    } else if (r.width > iW * 0.95) {
      msg = 'Move phone farther.';
      display = '📏 Move Farther';
    } else if (!clear) {
      msg = 'Hold phone steady.';
      display = '📷 Hold Steady';
    } else {
      msg = 'Center the document.';
      display = '🎯 Center';
    }

    _updateStatus(display, fs);
    await _guide(msg);
  }

  double _confidence(RecognizedText t, double bArea, double iArea) {
    double s = 0;
    if (t.text.length >= 30)
      s += 40;
    else if (t.text.length >= 15)
      s += 30;
    else if (t.text.length >= 5) s += 20;
    final r = bArea / iArea;
    if (r > 0.1)
      s += 30;
    else if (r > 0.05)
      s += 20;
    else
      s += 10;
    if (t.blocks.length >= 2)
      s += 15;
    else
      s += 10;
    int lines = 0;
    for (final b in t.blocks) lines += b.lines.length;
    if (lines >= 3)
      s += 15;
    else
      s += 10;
    return s.clamp(0, 100);
  }

  void _updateStatus(String msg, FrameStatus fs) {
    if (mounted && (_status != msg || _frameStatus != fs)) {
      setState(() {
        _status = msg;
        _frameStatus = fs;
      });
    }
  }

  void _resetReady() {
    _readyToCapture = false;
    _hasAnnouncedReady = false;
    _waitingForCapture = false;
    _stableCounter = 0;
    _reAnnounceTimer?.cancel();
    _lastGuidance = '';
  }

  Future<void> _guide(String msg) async {
    if (msg.isEmpty || _waitingForCapture || _hasAnnouncedReady) return;
    if (voiceService.isSpeaking) return;
    final now = DateTime.now();
    if (msg == _lastGuidance && now.difference(_lastGuidanceAt).inSeconds < 4)
      return;
    _lastGuidance = msg;
    _lastGuidanceAt = now;
    await voiceService.speak(msg);
  }

  Future<void> _announceReady() async {
    _analysisPaused = true;
    _waitingForCapture = true;
    await voiceService
        .speak('Image is clear. Say Capture to take the picture.');
    _analysisPaused = false;

    _reAnnounceTimer?.cancel();
    _reAnnounceTimer = Timer.periodic(const Duration(seconds: 6), (_) async {
      if (!mounted || _isCapturing || !_readyToCapture) {
        _reAnnounceTimer?.cancel();
        return;
      }
      if (!voiceService.isSpeaking) {
        await voiceService.speak('Say Capture to take the picture.');
      }
    });
  }

  Future<void> _capture() async {
    if (_isCapturing) return;
    _isCapturing = true;
    _waitingForCapture = false;
    _analysisPaused = true;
    _reAnnounceTimer?.cancel();
    _analysisTimer?.cancel();

    HapticFeedback.heavyImpact();
    _updateStatus('📸 Capturing...', FrameStatus.capturing);
    await voiceService.speak('Capturing. Processing image now.');

    try {
      final img = await _cam!.takePicture();
      final file = File(img.path);
      String text = '';
      OCRMode mode = widget.mode;

      if (widget.mode == OCRMode.urdu) {
        text = await API4AIService.extractText(file);
      } else if (widget.mode == OCRMode.english ||
          widget.mode == OCRMode.math) {
        final r =
            await _recognizer.processImage(InputImage.fromFilePath(file.path));
        text = r.text;
        if (text.trim().length < 10) {
          text = await API4AIService.extractText(file);
        }
        mode = widget.mode;
      } else {
        final r =
            await _recognizer.processImage(InputImage.fromFilePath(file.path));
        text = r.text;
        mode = OCRModeService.detectMode(text);
        if (mode == OCRMode.urdu || text.trim().length < 10) {
          text = await API4AIService.extractText(file);
          if (OCRModeService.detectMode(text) == OCRMode.urdu) {
            mode = OCRMode.urdu;
          }
        }
      }

      if (text.trim().isEmpty) {
        await voiceService.speak('Unable to read text. Please try again.');
        _restart();
        return;
      }

      setState(() {
        _extractedText = text;
        _detectedMode = mode;
        _status = '✓ Text Extracted';
        _frameStatus = FrameStatus.ready;
      });

      await voiceService.setLanguage(OCRModeService.getTTSLanguage(mode));
      await voiceService
          .speak('Text extraction successful. The detected text is:');
      await voiceService.speak(text);
      await voiceService.setLanguage('en-US');

      _waitingPostOCR = true;
      await voiceService.speak(
          'Do you want me to read this again, save it, or say no to cancel?');
    } catch (e) {
      await voiceService.speak('Unable to capture. Please try again.');
      _restart();
    }

    _isCapturing = false;
  }

  Future<void> _readExtracted() async {
    if (_extractedText.isEmpty) return;
    await voiceService
        .setLanguage(OCRModeService.getTTSLanguage(_detectedMode));
    await voiceService.speak(_extractedText);
    await voiceService.setLanguage('en-US');
    _waitingPostOCR = true;
    await voiceService.speak('Do you want me to read it again or save it?');
  }

  Future<void> _saveText() async {
    if (_extractedText.isEmpty) {
      await voiceService.speak('No text to save.');
      return;
    }
    try {
      bool perm = true;
      if (Platform.isAndroid) {
        var st = await Permission.storage.status;
        if (!st.isGranted) st = await Permission.storage.request();
        if (!st.isGranted) {
          var ms = await Permission.manageExternalStorage.status;
          if (!ms.isGranted)
            ms = await Permission.manageExternalStorage.request();
          perm = ms.isGranted;
        }
      }
      if (!perm) {
        await voiceService.speak('Storage permission denied.');
        return;
      }

      await voiceService.speak('Saving document.');
      final dl = Platform.isAndroid
          ? '/storage/emulated/0/Download'
          : (await getApplicationDocumentsDirectory()).path;
      final folder = Directory('$dl/SmartED_OCR');
      if (!await folder.exists()) await folder.create(recursive: true);
      final ts = DateTime.now();
      final name = 'OCR_${_detectedMode.label}_'
          '${ts.year}-${ts.month.toString().padLeft(2, '0')}-'
          '${ts.day.toString().padLeft(2, '0')}_'
          '${ts.hour.toString().padLeft(2, '0')}-'
          '${ts.minute.toString().padLeft(2, '0')}.txt';
      await File('${folder.path}/$name').writeAsString(_extractedText);
      await voiceService
          .speak('Document saved in Downloads, SmartED OCR folder.');
      _restart();
    } catch (e) {
      await voiceService.speak('Error saving document.');
    }
  }

  void _restart() {
    _analysisTimer?.cancel();
    if (mounted) {
      setState(() {
        _isCapturing = false;
        _readyToCapture = false;
        _textDetected = false;
        _imageClear = false;
        _stableCounter = 0;
        _lastGuidance = '';
        _waitingForCapture = false;
        _hasAnnouncedReady = false;
        _analysisPaused = false;
        _waitingPostOCR = false;
        _extractedText = '';
        _urduStep = 0;
        _urduCount = 0;
        _status = 'Point camera at document';
        _frameStatus = FrameStatus.idle;
      });
    }
    _reAnnounceTimer?.cancel();
    _startAnalysis();
  }

  @override
  void dispose() {
    _analysisTimer?.cancel();
    _reAnnounceTimer?.cancel();
    _cam?.dispose();
    _recognizer.close();
    super.dispose();
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text('Smart OCR - ${widget.mode.label}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: _cameraReady ? _buildCameraUI() : _buildLoading(),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        CircularProgressIndicator(color: Colors.green),
        SizedBox(height: 16),
        Text('Initializing Camera...',
            style: TextStyle(color: Colors.white, fontSize: 18)),
      ]),
    );
  }

  Widget _buildCameraUI() {
    return Column(children: [
      Expanded(
          flex: 3,
          child: Stack(children: [
            Positioned.fill(child: CameraPreview(_cam!)),
            Positioned.fill(
                child: CustomPaint(
                    painter: ScanningRectanglePainter(
              widthPercent: _wPct,
              heightPercent: _hPct,
              topPercent: _tPct,
              frameStatus: _frameStatus,
            ))),
            Positioned(
                top: 10,
                left: 20,
                right: 20,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                  decoration: BoxDecoration(
                      color: _statusBg(),
                      borderRadius: BorderRadius.circular(12)),
                  child: Text(_status,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold)),
                )),
            if (_waitingForCapture)
              Positioned(
                  top: 70,
                  left: 20,
                  right: 20,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 10, horizontal: 12),
                    decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.mic, color: Colors.white, size: 20),
                          SizedBox(width: 8),
                          Text("🎤 Say 'Capture' now",
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold)),
                        ]),
                  )),
            if (_waitingPostOCR)
              Positioned(
                  top: 70,
                  left: 20,
                  right: 20,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 12, horizontal: 12),
                    decoration: BoxDecoration(
                        color: Colors.purple.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Column(children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.mic, color: Colors.white, size: 20),
                            SizedBox(width: 8),
                            Text('🎤 Waiting for response',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold)),
                          ]),
                      SizedBox(height: 6),
                      Text("Say: 'Read again', 'Save it', or 'No'",
                          style: TextStyle(color: Colors.white, fontSize: 13)),
                    ]),
                  )),
            Positioned(
                bottom: 10,
                left: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _indicator('Text Detected', _textDetected),
                    const SizedBox(height: 6),
                    _indicator('Image Clear', _imageClear),
                    const SizedBox(height: 6),
                    _indicator('Ready to Capture', _readyToCapture),
                  ],
                )),
          ])),
      Container(
        padding: const EdgeInsets.all(12),
        color: Colors.black,
        child: SizedBox(
          width: double.infinity,
          height: 65,
          child: ElevatedButton.icon(
            onPressed: _readyToCapture && !_isCapturing ? _capture : null,
            icon: const Icon(Icons.camera_alt, size: 28),
            label: Text(_isUrdu ? 'Capture Urdu Text' : 'Capture Text',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: _readyToCapture ? Colors.green : Colors.grey,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.grey.shade700,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15)),
            ),
          ),
        ),
      ),
      Expanded(
          flex: 2,
          child: Container(
            width: double.infinity,
            color: Colors.black,
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              child: _extractedText.isEmpty
                  ? const Text('Captured text will appear here',
                      style: TextStyle(color: Colors.white70, fontSize: 18))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                          Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('📝 Extracted Text:',
                                    style: TextStyle(
                                        color: Colors.green,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold)),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                      color: _modeColor(_detectedMode),
                                      borderRadius: BorderRadius.circular(20)),
                                  child: Text(_detectedMode.label,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12)),
                                ),
                              ]),
                          const SizedBox(height: 8),
                          Text(_extractedText,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  height: 1.5),
                              textDirection: _detectedMode == OCRMode.urdu
                                  ? TextDirection.rtl
                                  : TextDirection.ltr),
                          const SizedBox(height: 16),
                          Row(children: [
                            Expanded(
                                child: ElevatedButton.icon(
                              onPressed: _readExtracted,
                              icon: const Icon(Icons.volume_up),
                              label: const Text('Read Again'),
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white),
                            )),
                            const SizedBox(width: 8),
                            Expanded(
                                child: ElevatedButton.icon(
                              onPressed: _saveText,
                              icon: const Icon(Icons.save),
                              label: const Text('Save'),
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  foregroundColor: Colors.white),
                            )),
                            const SizedBox(width: 8),
                            Expanded(
                                child: ElevatedButton.icon(
                              onPressed: _restart,
                              icon: const Icon(Icons.refresh),
                              label: const Text('New'),
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.orange,
                                  foregroundColor: Colors.white),
                            )),
                          ]),
                        ]),
            ),
          )),
    ]);
  }

  Color _modeColor(OCRMode m) {
    switch (m) {
      case OCRMode.urdu:
        return Colors.purple;
      case OCRMode.math:
        return Colors.deepOrange;
      case OCRMode.english:
        return Colors.blue;
      case OCRMode.auto:
        return Colors.teal;
    }
  }

  Color _statusBg() {
    switch (_frameStatus) {
      case FrameStatus.ready:
        return Colors.green.withOpacity(0.95);
      case FrameStatus.capturing:
        return Colors.blue.withOpacity(0.95);
      case FrameStatus.outOfFrame:
      case FrameStatus.noText:
        return Colors.red.withOpacity(0.85);
      case FrameStatus.adjusting:
        return Colors.orange.withOpacity(0.85);
      case FrameStatus.detecting:
        return Colors.yellow.withOpacity(0.85);
      case FrameStatus.idle:
        return Colors.black.withOpacity(0.75);
    }
  }

  Widget _indicator(String label, bool active) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
          color: active
              ? Colors.green.withOpacity(0.85)
              : Colors.red.withOpacity(0.75),
          borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(active ? Icons.check_circle : Icons.cancel,
            color: Colors.white, size: 16),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold)),
      ]),
    );
  }
}

// ── Enums & Painter ────────────────────────────────────────────────────────

enum FrameStatus {
  idle,
  noText,
  outOfFrame,
  adjusting,
  detecting,
  ready,
  capturing
}

class ScanningRectanglePainter extends CustomPainter {
  final double widthPercent, heightPercent, topPercent;
  final FrameStatus frameStatus;
  const ScanningRectanglePainter({
    required this.widthPercent,
    required this.heightPercent,
    required this.topPercent,
    required this.frameStatus,
  });

  Color get _color {
    switch (frameStatus) {
      case FrameStatus.ready:
        return Colors.greenAccent;
      case FrameStatus.capturing:
        return Colors.blueAccent;
      case FrameStatus.outOfFrame:
      case FrameStatus.noText:
        return Colors.redAccent;
      case FrameStatus.adjusting:
        return Colors.orangeAccent;
      case FrameStatus.detecting:
        return Colors.yellowAccent;
      case FrameStatus.idle:
        return Colors.white;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rW = size.width * widthPercent;
    final rH = size.height * heightPercent;
    final rL = (size.width - rW) / 2;
    final rT = size.height * topPercent;
    final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(rL, rT, rW, rH), const Radius.circular(20));

    final overlay = Paint()..color = Colors.black.withOpacity(0.5);
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(rect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, overlay);

    final border = Paint()
      ..color = _color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawRRect(rect, border);

    final corner = Paint()
      ..color = _color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    const cl = 30.0;
    for (final pts in [
      [Offset(rL, rT + cl), Offset(rL, rT), Offset(rL + cl, rT)],
      [Offset(rL + rW - cl, rT), Offset(rL + rW, rT), Offset(rL + rW, rT + cl)],
      [Offset(rL, rT + rH - cl), Offset(rL, rT + rH), Offset(rL + cl, rT + rH)],
      [
        Offset(rL + rW - cl, rT + rH),
        Offset(rL + rW, rT + rH),
        Offset(rL + rW, rT + rH - cl)
      ],
    ]) {
      canvas.drawLine(pts[0], pts[1], corner);
      canvas.drawLine(pts[1], pts[2], corner);
    }
  }

  @override
  bool shouldRepaint(ScanningRectanglePainter old) =>
      old.frameStatus != frameStatus;
}
