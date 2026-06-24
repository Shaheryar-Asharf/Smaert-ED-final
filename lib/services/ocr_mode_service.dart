/// OCR Modes:
/// - english: Offline ML Kit (Latin script)
/// - math: Offline ML Kit (with math symbol awareness)
/// - urdu: Online Cloud Vision API (Arabic script)
/// - auto: Try ML Kit first, auto-detect, fallback to Cloud Vision if Urdu
enum OCRMode { english, math, urdu, auto }

extension OCRModeUi on OCRMode {
  String get label {
    switch (this) {
      case OCRMode.english:
        return 'English';
      case OCRMode.math:
        return 'Math';
      case OCRMode.urdu:
        return 'Urdu';
      case OCRMode.auto:
        return 'Auto Detect';
    }
  }

  String get description {
    switch (this) {
      case OCRMode.english:
        return 'Offline – ML Kit';
      case OCRMode.math:
        return 'Offline – ML Kit (Math symbols)';
      case OCRMode.urdu:
        return 'Online – Cloud Vision (Internet required)';
      case OCRMode.auto:
        return 'Smart detection';
    }
  }

  bool get requiresInternet => this == OCRMode.urdu;

  bool get canUseMLKit =>
      this == OCRMode.english || this == OCRMode.math || this == OCRMode.auto;
}

class OCRModeService {
  static final RegExp _urduRegex = RegExp(r'[\u0600-\u06FF]');

  static final RegExp _mathRegex = RegExp(
    r'[²³⁴⁵⁶⁷⁸⁹⁰¹√∫∑∏±×÷≤≥≠≈∞π∂∆∇θαβγλμσΩ]'
    r'|\d+\s*[+\-*/=^]\s*\d+'
    r'|[a-zA-Z]\s*=\s*\d+'
    r'|\d+\s*\^\s*\d+'
    r'|sin\s*\(|cos\s*\(|tan\s*\(|log\s*\(',
    caseSensitive: false,
  );

  static OCRMode detectMode(String text) {
    if (text.trim().isEmpty) return OCRMode.english;

    if (_urduRegex.hasMatch(text)) {
      return OCRMode.urdu;
    }

    if (_mathRegex.hasMatch(text)) {
      return OCRMode.math;
    }

    return OCRMode.english;
  }

  static String getTTSLanguage(OCRMode mode) {
    switch (mode) {
      case OCRMode.urdu:
        return 'ur-PK';
      case OCRMode.english:
      case OCRMode.math:
      case OCRMode.auto:
        return 'en-US';
    }
  }

  static String getDetectedAnnouncement(OCRMode mode) {
    switch (mode) {
      case OCRMode.urdu:
        return 'Urdu text detected. Switching to Urdu mode.';
      case OCRMode.math:
        return 'Math content detected. Switching to Math mode.';
      case OCRMode.english:
        return 'English text detected.';
      case OCRMode.auto:
        return 'Auto detection mode.';
    }
  }

  static OCRMode? parseModeFromCommand(String command) {
    final lower = command.toLowerCase().trim();

    if (lower.contains('urdu') || lower.contains('اردو')) {
      return OCRMode.urdu;
    }
    if (lower.contains('math') ||
        lower.contains('maths') ||
        lower.contains('mathematics') ||
        lower.contains('equation') ||
        lower.contains('number')) {
      return OCRMode.math;
    }
    if (lower.contains('english')) {
      return OCRMode.english;
    }
    if (lower.contains('auto') ||
        lower.contains('detect') ||
        lower.contains('automatic')) {
      return OCRMode.auto;
    }
    return null;
  }
}
