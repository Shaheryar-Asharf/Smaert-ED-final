import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../widgets/global_fabs.dart';
import '../services/voice_assistant_mixin.dart';
import '../services/ocr_mode_service.dart';
import 'live_ocr_camera_page.dart';

class OCRReaderPage extends StatefulWidget {
  const OCRReaderPage({super.key});

  @override
  State<OCRReaderPage> createState() => _OCRReaderPageState();
}

class _OCRReaderPageState extends State<OCRReaderPage>
    with VoiceAssistantMixin {
  final TextRecognizer _textRecognizer =
      TextRecognizer(script: TextRecognitionScript.latin);
  final ScrollController _scrollController = ScrollController();

  String _extractedText = '';
  bool _isProcessing = false;
  OCRMode _selectedMode = OCRMode.auto;
  OCRMode _detectedMode = OCRMode.auto;

  // State flags for multi-turn voice flow
  bool _waitingForMode = false;
  bool _waitingForSaveResponse = false;
  bool _waitingForReadAgain = false;

  // ── Voice ──────────────────────────────────────────────────────────────────

  @override
  Future<void> readPageContent() async {
    await voiceService.speak('OCR Reader page. '
        'Say English, Math, Urdu, or Auto to choose a mode. '
        'Then say Scan or Camera to start scanning. '
        'Say back to go back.');
    _waitingForMode = true;
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    final c = command.toLowerCase().trim();

    // ── Mode selection ──
    if (_waitingForMode) {
      final mode = OCRModeService.parseModeFromCommand(c);
      if (mode != null) {
        _waitingForMode = false;
        setState(() => _selectedMode = mode);
        await voiceService.speak('${mode.label} mode selected. '
            'Say Scan or Camera to start scanning.');
        return;
      }
      // Not a mode command — fall through to normal commands
    }

    // ── Read again confirmation ──
    if (_waitingForReadAgain) {
      _waitingForReadAgain = false;
      if (c.contains('yes') || c.contains('again') || c.contains('repeat')) {
        await _readText();
        return;
      }
      await _askToSave();
      return;
    }

    // ── Save confirmation ──
    if (_waitingForSaveResponse) {
      _waitingForSaveResponse = false;
      if (c.contains('yes') || c.contains('save')) {
        await _saveText();
        return;
      }
      await voiceService.speak('Okay, document not saved.');
      return;
    }

    // ── Open camera / scan ──
    if (c.contains('scan') ||
        c.contains('camera') ||
        c.contains('open camera') ||
        c.contains('start')) {
      await readAction('Opening camera.');
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LiveOCRCameraPage(mode: _selectedMode),
          ),
        );
      }
      return;
    }

    // ── Read extracted text ──
    if ((c.contains('read') || c.contains('repeat')) &&
        _extractedText.isNotEmpty) {
      await _readText();
      return;
    }

    // ── Save ──
    if (c.contains('save') && _extractedText.isNotEmpty) {
      await _saveText();
      return;
    }

    // ── Change mode ──
    if (c.contains('change mode') || c.contains('switch mode')) {
      await voiceService
          .speak('Which mode? Say English, Math, Urdu, or Auto detect.');
      _waitingForMode = true;
      return;
    }
  }

  Future<void> _readText() async {
    if (_extractedText.isEmpty) return;
    await voiceService
        .setLanguage(OCRModeService.getTTSLanguage(_detectedMode));
    await voiceService.speak(_extractedText);
    await voiceService.setLanguage('en-US');
    _waitingForReadAgain = true;
    await voiceService.speak('Do you want me to read it again?');
  }

  Future<void> _askToSave() async {
    _waitingForSaveResponse = true;
    await voiceService.speak('Do you want to save this document?');
  }

  Future<void> _saveText() async {
    if (_extractedText.isEmpty) {
      await voiceService.speak('No text to save.');
      return;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file =
          File('${dir.path}/ocr_${DateTime.now().millisecondsSinceEpoch}.txt');
      await file.writeAsString(_extractedText);
      await voiceService.speak('Document saved successfully.');
    } catch (e) {
      await voiceService.speak('Error saving document.');
    }
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('OCR Reader'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Chip(
              label: Text(_selectedMode.label,
                  style: const TextStyle(fontSize: 12)),
              backgroundColor: Colors.white,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              voiceService.isListening
                  ? Icons.mic
                  : voiceService.isSpeaking
                      ? Icons.volume_up
                      : Icons.mic_off,
              color: voiceService.isListening
                  ? Colors.red
                  : voiceService.isSpeaking
                      ? Colors.yellow
                      : Colors.white70,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildModeSelector(),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                height: 80,
                child: ElevatedButton.icon(
                  onPressed: _isProcessing
                      ? null
                      : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  LiveOCRCameraPage(mode: _selectedMode),
                            ),
                          );
                        },
                  icon: const Icon(Icons.camera_alt, size: 32),
                  label: const Text('Scan with Camera',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (_isProcessing)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Column(children: [
                  CircularProgressIndicator(color: Colors.green),
                  SizedBox(height: 10),
                  Text('Processing image...', style: TextStyle(fontSize: 16)),
                ]),
              ),
            if (_extractedText.isNotEmpty) _buildResultCard(),
            const SizedBox(height: 80),
          ],
        ),
      ),
      floatingActionButton: const GlobalFABs(notesContextTitle: 'OCR Reader'),
    );
  }

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.translate, color: Colors.green),
            SizedBox(width: 8),
            Text('Select OCR Mode',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ]),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: OCRMode.values.map((mode) {
              final selected = _selectedMode == mode;
              return ChoiceChip(
                label: Text(mode.label),
                selected: selected,
                selectedColor: _modeColor(mode).withOpacity(0.3),
                labelStyle: TextStyle(
                  color: selected ? _modeColor(mode) : Colors.black,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
                onSelected: (_) async {
                  setState(() => _selectedMode = mode);
                  await voiceService.speak('${mode.label} mode selected.');
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 4),
          Text(
            _selectedMode == OCRMode.auto
                ? 'Will auto-detect language from image'
                : _selectedMode.description,
            style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Extracted Text',
                  style: TextStyle(
                      color: Colors.green,
                      fontSize: 18,
                      fontWeight: FontWeight.bold)),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _modeColor(_detectedMode),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(_detectedMode.label,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12)),
              ),
            ],
          ),
          const Divider(color: Colors.grey),
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 300),
            child: SingleChildScrollView(
              controller: _scrollController,
              child: Text(
                _extractedText,
                style: const TextStyle(
                    color: Colors.white, fontSize: 20, height: 1.6),
                textDirection: _detectedMode == OCRMode.urdu
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                textAlign: _detectedMode == OCRMode.urdu
                    ? TextAlign.right
                    : TextAlign.left,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _readText,
                  icon: const Icon(Icons.volume_up, size: 20),
                  label: const Text('Read'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _saveText,
                  icon: const Icon(Icons.save, size: 20),
                  label: const Text('Save'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => setState(() {
                    _extractedText = '';
                    _detectedMode = OCRMode.auto;
                  }),
                  icon: const Icon(Icons.refresh, size: 20),
                  label: const Text('Clear'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _modeColor(OCRMode mode) {
    switch (mode) {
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

  @override
  void dispose() {
    _scrollController.dispose();
    _textRecognizer.close();
    super.dispose();
  }
}
