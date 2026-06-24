import '../models/message.dart';

class LanguageDetector {
  static final RegExp _urduScript = RegExp(r'[؀-ۿݐ-ݿ]');
  static final RegExp _devanagari = RegExp(r'[ऀ-ॿ]');
  static final RegExp _mathHints = RegExp(
    r'(\\\(|\\\[|\$\$|=|\+|\-|\*|/|\^|sqrt|integral|derivative|equation|solve|x\s*\^|sin|cos|tan|log)',
    caseSensitive: false,
  );

  static MessageLanguage detect(String text) {
    if (text.isEmpty) return MessageLanguage.english;
    final hasUrdu = _urduScript.hasMatch(text) || _devanagari.hasMatch(text);
    final hasMath = _mathHints.hasMatch(text);
    final urduChars = _urduScript.allMatches(text).length +
        _devanagari.allMatches(text).length;
    final hasEnglishWord = RegExp(r'[A-Za-z]{3,}').hasMatch(text);

    if (hasUrdu && hasEnglishWord) return MessageLanguage.mixed;
    if (hasUrdu && urduChars > 2) return MessageLanguage.urdu;
    if (hasMath && !hasUrdu) return MessageLanguage.math;
    return MessageLanguage.english;
  }

  static String localeFor(MessageLanguage lang) {
    switch (lang) {
      case MessageLanguage.urdu:
      case MessageLanguage.mixed:
        return 'ur-PK';
      case MessageLanguage.english:
      case MessageLanguage.math:
        return 'en-US';
    }
  }
}
