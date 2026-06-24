import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/message.dart';
import '../services/api_service.dart';
import '../utils/language_detector.dart';

enum ModelChoice { llama3, openai, gemini, auto }

extension ModelChoiceX on ModelChoice {
  String get apiName => switch (this) {
        ModelChoice.llama3 => 'llama3',
        ModelChoice.openai => 'openai',
        ModelChoice.gemini => 'gemini',
        ModelChoice.auto => 'auto',
      };
  String get label => switch (this) {
        ModelChoice.llama3 => 'Llama 3',
        ModelChoice.openai => 'OpenAI',
        ModelChoice.gemini => 'Gemini',
        ModelChoice.auto => 'Auto',
      };
}

class ChatProvider extends ChangeNotifier {
  final ApiService api = ApiService();
  final List<ChatMessage> _messages = [];
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  static const String _prefsKey = 'chat_history_v1';
  static const Duration _retention = Duration(days: 7);

  ModelChoice _model = ModelChoice.auto;
  ModelChoice get model => _model;
  set model(ModelChoice v) {
    _model = v;
    notifyListeners();
  }

  bool _busy = false;
  bool get busy => _busy;

  bool _historyLoaded = false;
  bool get historyLoaded => _historyLoaded;

  Future<void> loadHistory() async {
    if (_historyLoaded) return;
    _historyLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      final cutoff = DateTime.now().subtract(_retention);
      final loaded = list
          .map(ChatMessage.fromJson)
          .where((m) => m.time.isAfter(cutoff))
          .toList();
      _messages.insertAll(0, loaded);
      notifyListeners();
      if (loaded.length != list.length) {
        await _persist();
      }
    } catch (e) {
      debugPrint('[Chat] loadHistory failed: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final cutoff = DateTime.now().subtract(_retention);
      final keep = _messages
          .where((m) => !m.isStreaming && m.time.isAfter(cutoff))
          .map((m) => m.toJson())
          .toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(keep));
    } catch (e) {
      debugPrint('[Chat] persist failed: $e');
    }
  }

  void seedGreeting() {
    if (_messages.isNotEmpty) return;
    _messages.add(
      ChatMessage(
        text:
            'Assalam-o-Alaikum! Say "hi smart e d" anytime, or tap the screen. '
            'Ask me anything in English, Urdu, or Maths — I\'ll search your '
            'uploaded notes and answer.',
        sender: Sender.bot,
        language: MessageLanguage.english,
      ),
    );
    notifyListeners();
  }

  String addUserAndStartBot(String userText) {
    final userLang = LanguageDetector.detect(userText);
    _messages.add(
      ChatMessage(
        text: userText,
        sender: Sender.user,
        language: userLang,
      ),
    );
    final placeholder = ChatMessage(
      text: '',
      sender: Sender.bot,
      isStreaming: true,
      language: userLang,
    );
    _messages.add(placeholder);
    _busy = true;
    notifyListeners();
    return placeholder.id;
  }

  void appendStream(String botId, String chunk) {
    final i = _messages.indexWhere((m) => m.id == botId);
    if (i == -1) return;
    _messages[i] = _messages[i].copyWith(text: _messages[i].text + chunk);
    notifyListeners();
  }

  void finishStream(String botId, {List<String> sources = const []}) {
    final i = _messages.indexWhere((m) => m.id == botId);
    if (i == -1) return;
    _messages[i] = _messages[i].copyWith(
      isStreaming: false,
      sources: sources,
    );
    _busy = false;
    notifyListeners();
    unawaited(_persist());
  }

  static const int _historyTurns = 8;

  List<Map<String, String>> _historyForApi() {
    final history = <Map<String, String>>[];
    for (final m in _messages) {
      if (m.isStreaming) continue;
      final text = m.text.trim();
      if (text.isEmpty) continue;
      history.add({
        'role': m.sender == Sender.user ? 'user' : 'assistant',
        'content': text,
      });
    }
    if (history.length <= _historyTurns) return history;
    return history.sublist(history.length - _historyTurns);
  }

  Future<ChatMessage> askOnce(String userText) async {
    final history = _historyForApi();
    final id = addUserAndStartBot(userText);
    final lang = LanguageDetector.detect(userText);
    final res = await api.ask(
      query: userText,
      language: lang,
      model: _model.apiName,
      history: history,
    );
    final i = _messages.indexWhere((m) => m.id == id);
    final replyLang = LanguageDetector.detect(res.text);
    _messages[i] = _messages[i].copyWith(
      text: res.text,
      isStreaming: false,
      sources: res.sources,
      language: replyLang,
    );
    _busy = false;
    notifyListeners();
    unawaited(_persist());
    return _messages[i];
  }

  Future<void> clear() async {
    _messages.clear();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {}
  }
}
