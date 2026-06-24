import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/chat_provider.dart';
import '../providers/voice_provider.dart';
import '../theme/app_theme.dart';

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  final _items = <_UploadItem>[];
  bool _busy = false;

  Future<void> _pickByVoice() async {
    if (_busy) return;
    final voice = context.read<VoiceProvider>();
    final api = context.read<ChatProvider>().api;
    setState(() => _busy = true);
    try {
      await voice.runVoiceUpload(
        uploadFile: (File file) async {
          final name = file.path.split(Platform.pathSeparator).last;
          setState(() {
            _items.add(_UploadItem(
              name: name,
              path: file.path,
            )..status = _UploadStatus.uploading);
          });
          final ok = await api.uploadPdf(file.path, name);
          setState(() {
            _items.last.status =
                ok ? _UploadStatus.done : _UploadStatus.failed;
          });
          return ok;
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: kIsWeb,
    );
    if (result == null) return;
    setState(() {
      for (final f in result.files) {
        if (kIsWeb && f.bytes != null) {
          _items.add(_UploadItem(name: f.name, bytes: f.bytes));
        } else if (f.path != null) {
          _items.add(_UploadItem(name: f.name, path: f.path));
        }
      }
    });
  }

  Future<void> _uploadAll() async {
    if (_items.isEmpty || _busy) return;
    setState(() => _busy = true);
    final api = context.read<ChatProvider>().api;
    for (final it in _items) {
      if (it.status == _UploadStatus.done) continue;
      setState(() => it.status = _UploadStatus.uploading);
      final ok = it.bytes != null
          ? await api.uploadPdfBytes(it.bytes!, it.name)
          : await api.uploadPdf(it.path!, it.name);
      setState(() =>
          it.status = ok ? _UploadStatus.done : _UploadStatus.failed);
    }
    setState(() => _busy = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Ingestion queued. RAG index will update.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Upload notes (PDF)')),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? [const Color(0xFF0F1430), AppTheme.bgDark]
                : [const Color(0xFFE8ECFB), AppTheme.bgLight],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.black.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark ? Colors.white12 : Colors.black12,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: AppTheme.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'PDFs are OCR-processed and embedded into your vector DB on the backend, then used by RAG to ground answers.',
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.black87,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: _items.isEmpty
                    ? Center(
                        child: Text(
                          'No files selected yet.',
                          style: TextStyle(
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _Tile(item: _items[i]),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    backgroundColor: AppTheme.primary,
                  ),
                  onPressed: _busy ? null : _pickByVoice,
                  icon: const Icon(Icons.record_voice_over_outlined),
                  label: const Text(
                    'Upload by Voice',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _pick,
                        icon: const Icon(Icons.attach_file),
                        label: const Text('Pick PDFs'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _uploadAll,
                        icon: _busy
                            ? const SizedBox(
                                height: 16,
                                width: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.cloud_upload_outlined),
                        label: Text(_busy ? 'Uploading…' : 'Upload to RAG'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _UploadStatus { pending, uploading, done, failed }

class _UploadItem {
  _UploadItem({required this.name, this.path, this.bytes})
      : assert(path != null || bytes != null);
  final String name;
  final String? path;
  final Uint8List? bytes;
  _UploadStatus status = _UploadStatus.pending;
}

class _Tile extends StatelessWidget {
  const _Tile({required this.item});
  final _UploadItem item;

  Color get _color => switch (item.status) {
        _UploadStatus.done => Colors.greenAccent,
        _UploadStatus.failed => Colors.redAccent,
        _UploadStatus.uploading => AppTheme.accent,
        _UploadStatus.pending => Colors.white60,
      };
  IconData get _icon => switch (item.status) {
        _UploadStatus.done => Icons.check_circle,
        _UploadStatus.failed => Icons.error,
        _UploadStatus.uploading => Icons.cloud_upload,
        _UploadStatus.pending => Icons.picture_as_pdf,
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(_icon, color: _color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF15192B),
              ),
            ),
          ),
          if (item.status == _UploadStatus.uploading)
            const SizedBox(
              height: 14,
              width: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
    );
  }
}
