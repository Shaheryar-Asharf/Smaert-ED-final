import 'package:uuid/uuid.dart';

enum Sender { user, bot }

enum MessageLanguage { english, urdu, math, mixed }

class ChatMessage {
  final String id;
  final String text;
  final Sender sender;
  final DateTime time;
  final MessageLanguage language;
  final List<String> sources;
  final bool isStreaming;

  ChatMessage({
    String? id,
    required this.text,
    required this.sender,
    DateTime? time,
    this.language = MessageLanguage.english,
    this.sources = const [],
    this.isStreaming = false,
  })  : id = id ?? const Uuid().v4(),
        time = time ?? DateTime.now();

  ChatMessage copyWith({
    String? text,
    bool? isStreaming,
    List<String>? sources,
    MessageLanguage? language,
  }) {
    return ChatMessage(
      id: id,
      text: text ?? this.text,
      sender: sender,
      time: time,
      language: language ?? this.language,
      sources: sources ?? this.sources,
      isStreaming: isStreaming ?? this.isStreaming,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'sender': sender.name,
        'time': time.toIso8601String(),
        'language': language.name,
        'sources': sources,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: j['id'] as String?,
        text: (j['text'] as String?) ?? '',
        sender: Sender.values.firstWhere(
          (s) => s.name == j['sender'],
          orElse: () => Sender.bot,
        ),
        time: DateTime.tryParse(j['time'] as String? ?? '') ?? DateTime.now(),
        language: MessageLanguage.values.firstWhere(
          (l) => l.name == j['language'],
          orElse: () => MessageLanguage.english,
        ),
        sources: (j['sources'] as List?)?.cast<String>() ?? const [],
      );
}
