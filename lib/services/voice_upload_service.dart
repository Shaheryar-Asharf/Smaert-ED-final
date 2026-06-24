import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class VoiceUploadService {
  Future<List<File>> scanForPdfs() async {
    final dirs = await _candidateDirs();
    final out = <File>[];
    for (final dir in dirs) {
      try {
        if (!await dir.exists()) continue;
        await for (final entity
            in dir.list(recursive: false, followLinks: false)) {
          if (entity is File &&
              entity.path.toLowerCase().endsWith('.pdf')) {
            out.add(entity);
          }
        }
      } catch (e) {
        debugPrint('[VoiceUpload] skipped ${dir.path}: $e');
      }
    }
    final seen = <String>{};
    final unique = <File>[];
    for (final f in out) {
      final base = _basename(f.path).toLowerCase();
      if (seen.add(base)) unique.add(f);
    }
    unique.sort((a, b) =>
        _basename(a.path).toLowerCase().compareTo(_basename(b.path).toLowerCase()));
    return unique;
  }

  Future<List<Directory>> _candidateDirs() async {
    final list = <Directory>[];
    try {
      final ext = await getExternalStorageDirectory();
      if (ext != null) list.add(ext);
    } catch (_) {}
    try {
      final docs = await getApplicationDocumentsDirectory();
      list.add(docs);
    } catch (_) {}
    if (Platform.isAndroid) {
      list.addAll([
        Directory('/storage/emulated/0/Download'),
        Directory('/storage/emulated/0/Downloads'),
        Directory('/storage/emulated/0/Documents'),
        Directory('/storage/emulated/0/Smarted'),
      ]);
    }
    return list;
  }

  String describe(List<File> pdfs) {
    if (pdfs.isEmpty) {
      return 'I could not find any PDF files on your phone. '
          'Place your notes inside the Download or Documents folder, '
          'and tap upload again.';
    }
    final buf = StringBuffer()
      ..write('I found ')
      ..write(pdfs.length)
      ..write(pdfs.length == 1 ? ' PDF. ' : ' PDFs. ');
    final cap = pdfs.length > 9 ? 9 : pdfs.length;
    for (var i = 0; i < cap; i++) {
      final name = _basename(pdfs[i].path).replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');
      buf
        ..write('Number ')
        ..write(i + 1)
        ..write(': ')
        ..write(_speakable(name))
        ..write('. ');
    }
    if (pdfs.length > cap) {
      buf
        ..write('And ')
        ..write(pdfs.length - cap)
        ..write(' more. ');
    }
    buf.write('Say the number, or part of the file name, to upload.');
    return buf.toString();
  }

  File? matchSpokenChoice(String spoken, List<File> candidates) {
    final s = spoken.toLowerCase().trim();
    if (s.isEmpty || candidates.isEmpty) return null;

    final tokens = s
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    const numberWords = <String, int>{
      'one': 1, 'first': 1, 'pehla': 1, 'pehli': 1,
      'two': 2, 'second': 2, 'doosra': 2, 'doosri': 2,
      'three': 3, 'third': 3, 'teesra': 3, 'teesri': 3,
      'four': 4, 'fourth': 4, 'chautha': 4, 'chauthi': 4,
      'five': 5, 'fifth': 5, 'paanchwa': 5,
      'six': 6, 'sixth': 6,
      'seven': 7, 'seventh': 7,
      'eight': 8, 'eighth': 8,
      'nine': 9, 'ninth': 9,
      'ten': 10, 'tenth': 10,
    };

    for (final t in tokens) {
      final n = int.tryParse(t) ?? numberWords[t];
      if (n != null && n >= 1 && n <= candidates.length) {
        return candidates[n - 1];
      }
    }

    File? best;
    var bestScore = 0;
    for (final f in candidates) {
      final name = _basename(f.path)
          .toLowerCase()
          .replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')
          .replaceAll(RegExp(r'[_\-]'), ' ');
      var score = 0;
      for (final t in tokens) {
        if (t.length < 2) continue;
        if (name.contains(t)) score += t.length;
      }
      if (score > bestScore) {
        bestScore = score;
        best = f;
      }
    }
    return best;
  }

  String _basename(String p) {
    final i = p.lastIndexOf(Platform.pathSeparator);
    if (i == -1) {
      final j = p.lastIndexOf('/');
      return j == -1 ? p : p.substring(j + 1);
    }
    return p.substring(i + 1);
  }

  String _speakable(String name) {
    return name
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
