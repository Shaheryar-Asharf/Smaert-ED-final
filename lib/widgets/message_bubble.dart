import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../models/message.dart';
import '../theme/app_theme.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.msg});
  final ChatMessage msg;

  bool get _isUser => msg.sender == Sender.user;
  bool get _isUrdu =>
      msg.language == MessageLanguage.urdu ||
      msg.language == MessageLanguage.mixed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = _isUser
        ? (isDark ? AppTheme.userBubbleDark : AppTheme.userBubbleLight)
        : (isDark ? AppTheme.botBubbleDark : AppTheme.botBubbleLight);
    final align = _isUser ? Alignment.centerRight : Alignment.centerLeft;
    final textDir = _isUrdu ? TextDirection.rtl : TextDirection.ltr;
    final textColor = isDark ? Colors.white : const Color(0xFF15192B);

    return Align(
      alignment: align,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(_isUser ? 18 : 4),
            bottomRight: Radius.circular(_isUser ? 4 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment: _isUser
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            _buildBody(textDir, textColor),
            if (msg.isStreaming) ...[
              const SizedBox(height: 6),
              _TypingDots(color: textColor),
            ],
            if (msg.sources.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: msg.sources
                    .take(3)
                    .map((s) => _SourceChip(label: s, color: textColor))
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBody(TextDirection dir, Color textColor) {
    if (msg.language == MessageLanguage.math && _hasLatex(msg.text)) {
      return _renderMixedMath(msg.text, textColor);
    }
    return Text(
      msg.text,
      textDirection: dir,
      style: TextStyle(
        color: textColor,
        fontSize: 15,
        height: 1.35,
      ),
    );
  }

  bool _hasLatex(String s) =>
      s.contains(r'\(') ||
      s.contains(r'\[') ||
      s.contains(r'$$') ||
      RegExp(r'\$[^\$]+\$').hasMatch(s);

  Widget _renderMixedMath(String s, Color textColor) {
    final regex = RegExp(r'(\$\$[^\$]+\$\$|\$[^\$]+\$)');
    final spans = <InlineSpan>[];
    int last = 0;
    for (final m in regex.allMatches(s)) {
      if (m.start > last) {
        spans.add(TextSpan(text: s.substring(last, m.start)));
      }
      var tex = m.group(0)!;
      final block = tex.startsWith(r'$$');
      tex = tex.replaceAll(r'$$', '').replaceAll(r'$', '');
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Math.tex(
            tex,
            mathStyle: block ? MathStyle.display : MathStyle.text,
            textStyle: TextStyle(color: textColor, fontSize: 15),
          ),
        ),
      );
      last = m.end;
    }
    if (last < s.length) spans.add(TextSpan(text: s.substring(last)));
    return RichText(
      text: TextSpan(
        style: TextStyle(color: textColor, fontSize: 15, height: 1.4),
        children: spans,
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots({required this.color});
  final Color color;

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final t = ((_c.value + i * 0.2) % 1.0);
            final opacity =
                (0.3 + 0.7 * (1 - (2 * t - 1).abs())).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: CircleAvatar(
                radius: 3,
                backgroundColor: widget.color.withValues(alpha: opacity),
              ),
            );
          }),
        );
      },
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.description_outlined, size: 12, color: color.withValues(alpha: 0.7)),
          const SizedBox(width: 4),
          Text(
            label.length > 28 ? '${label.substring(0, 26)}…' : label,
            style: TextStyle(color: color.withValues(alpha: 0.7), fontSize: 11),
          ),
        ],
      ),
    );
  }
}
