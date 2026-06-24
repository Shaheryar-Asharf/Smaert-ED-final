enum VoiceCommandType { navigate, action, input, quiz, read, back, unknown }

class VoiceCommandParser {
  static bool isBackCommand(String command) {
    final c = command.toLowerCase().trim();
    return c == 'back' ||
        c == 'go back' ||
        c.contains('go back') ||
        c.contains('previous page') ||
        c.contains('return') ||
        c == 'cancel';
  }

  static bool isLoginCommand(String command) {
    final c = command.toLowerCase();
    return c.contains('login') ||
        c.contains('log in') ||
        c.contains('sign in') ||
        c.contains('submit');
  }

  static bool isRegisterCommand(String command) {
    final c = command.toLowerCase();
    return c.contains('register') ||
        c.contains('sign up') ||
        c.contains('create account');
  }

  static bool isReadCommand(String command) {
    final c = command.toLowerCase().trim();
    if (c.contains('note') ||
        c.contains('chapter') ||
        RegExp(r'\d').hasMatch(c)) {
      return false;
    }
    return c == 'read' ||
        c.contains('repeat') ||
        c.contains('say again') ||
        c.contains('help') ||
        c.contains('what can');
  }

  static bool isQuizCommand(String command) {
    final c = command.toLowerCase().trim();
    return c.contains('quiz') ||
        c.contains('quizzes') ||
        c.contains('assessment') ||
        RegExp(r'\b(take|start|open|begin)\s+(a\s+|the\s+)?quiz\b')
            .hasMatch(c) ||
        RegExp(r'\b(take|start|open)\s+(a\s+|the\s+)?test\b').hasMatch(c);
  }

  static bool isStartLearningCommand(String command) {
    final c = command.toLowerCase();
    if (isQuizCommand(command)) return false;
    if (isReadCommand(command)) return false;
    return c.contains('start learning') ||
        c.contains('start reading') ||
        c.contains('begin learning') ||
        c.contains('open content') ||
        c.contains('read content') ||
        c.contains('read chapter') ||
        c.contains('play content') ||
        (c.contains('learn') && !c.contains('quiz')) ||
        (c.contains('begin') && !c.contains('quiz')) ||
        (c == 'start') ||
        (c == 'play');
  }

  static bool isGradedCommand(String command) {
    final c = command.toLowerCase();
    return c.contains('graded') && !c.contains('un');
  }

  static bool isUngradedCommand(String command) {
    final c = command.toLowerCase();
    return c.contains('ungraded') ||
        c.contains('without grade') ||
        c.contains('no grade');
  }

  // ── Number extraction ─────────────────────────────────────────────────────

  static int? extractChapterNumber(String command) {
    final c = command.toLowerCase().trim();

    // "chapter 3", "chapter three", "open chapter 5"
    final chapterDigit = RegExp(r'chapter\s+(\d+)').firstMatch(c);
    if (chapterDigit != null) return int.tryParse(chapterDigit.group(1)!);

    // Digit first — "chapter 1", "1", "open 3"
    final digit = RegExp(r'\b(\d+)\b').firstMatch(c);
    if (digit != null) return int.tryParse(digit.group(1)!);

    // Word numbers — use word boundaries to avoid false matches
    // e.g. "six" in "six" but not in "sixty"
    const words = {
      'one': 1,
      'two': 2,
      'three': 3,
      'four': 4,
      'five': 5,
      'six': 6,
      'seven': 7,
      'eight': 8,
      'nine': 9,
      'ten': 10,
      'eleven': 11,
      'twelve': 12,
      'thirteen': 13,
      'fourteen': 14,
      'fifteen': 15,
      'sixteen': 16,
      'seventeen': 17,
      'eighteen': 18,
      'nineteen': 19,
      'twenty': 20,
    };

    for (final e in words.entries) {
      // \b ensures we match whole word only
      if (RegExp('\\b${e.key}\\b').hasMatch(c)) return e.value;
    }
    return null;
  }

  static String? extractSubjectName(String command, List<String> subjects) {
    final c = command.toLowerCase();
    for (final s in subjects) {
      if (c.contains(s.toLowerCase())) return s;
    }
    final m = RegExp(r'open\s+(.+)').firstMatch(c);
    if (m != null) {
      final candidate = m.group(1)!.trim();
      for (final s in subjects) {
        if (s.toLowerCase().contains(candidate) ||
            candidate.contains(s.toLowerCase())) {
          return s;
        }
      }
    }
    return null;
  }

  static Map<String, String>? extractInputData(String command) {
    final c = command.toLowerCase().trim();

    final email =
        RegExp(r'(?:my\s+)?email(?:\s+address)?\s+is\s+(.+)').firstMatch(c);
    if (email != null) {
      return {'field': 'email', 'value': email.group(1)!.trim()};
    }

    final pass = RegExp(r'(?:my\s+)?password\s+is\s+(.+)').firstMatch(c);
    if (pass != null) {
      return {'field': 'password', 'value': pass.group(1)!.trim()};
    }

    final name =
        RegExp(r'(?:my\s+)?(?:full\s+)?name\s+is\s+(.+)').firstMatch(c);
    if (name != null) return {'field': 'name', 'value': name.group(1)!.trim()};

    final roll =
        RegExp(r'(?:my\s+)?roll(?:\s+number|\s+no)?\s+is\s+(.+)').firstMatch(c);
    if (roll != null) return {'field': 'roll', 'value': roll.group(1)!.trim()};

    final age =
        RegExp(r'(?:(?:my\s+)?age\s+is\s+|i\s+am\s+)(\d+)').firstMatch(c);
    if (age != null) return {'field': 'age', 'value': age.group(1)!.trim()};

    if (c.contains('class nine') ||
        c.contains('class 9') ||
        c.contains('ninth')) {
      return {'field': 'class', 'value': 'class9'};
    }
    if (c.contains('class ten') ||
        c.contains('class 10') ||
        c.contains('tenth')) {
      return {'field': 'class', 'value': 'class10'};
    }
    if (c.contains('class eleven') ||
        c.contains('class 11') ||
        c.contains('eleventh')) {
      return {'field': 'class', 'value': 'class11'};
    }
    if (c.contains('class twelve') ||
        c.contains('class 12') ||
        c.contains('twelfth')) {
      return {'field': 'class', 'value': 'class12'};
    }

    if (RegExp(r'\b(male|man|boy)\b').hasMatch(c) && !c.contains('female')) {
      return {'field': 'gender', 'value': 'Male'};
    }
    if (RegExp(r'\b(female|woman|girl)\b').hasMatch(c)) {
      return {'field': 'gender', 'value': 'Female'};
    }
    if (c.contains('other') && c.contains('gender')) {
      return {'field': 'gender', 'value': 'Other'};
    }

    final user = RegExp(r'(?:my\s+)?username\s+is\s+(.+)').firstMatch(c);
    if (user != null) {
      return {'field': 'username', 'value': user.group(1)!.trim()};
    }

    return null;
  }

  static VoiceCommandType parseCommandType(String command) {
    if (isBackCommand(command)) return VoiceCommandType.back;
    if (isReadCommand(command)) return VoiceCommandType.read;
    if (isLoginCommand(command)) return VoiceCommandType.action;
    if (isQuizCommand(command)) return VoiceCommandType.quiz;
    final c = command.toLowerCase();
    if (c.contains('open') || c.contains('go to') || c.contains('navigate')) {
      return VoiceCommandType.navigate;
    }
    if (extractInputData(command) != null) return VoiceCommandType.input;
    return VoiceCommandType.unknown;
  }

  static ParsedCommand parse(String command) {
    final type = parseCommandType(command);
    return ParsedCommand(
        type, command, type == VoiceCommandType.unknown ? 0.2 : 0.85);
  }
}

class ParsedCommand {
  final VoiceCommandType type;
  final String text;
  final double confidence;
  ParsedCommand(this.type, this.text, this.confidence);
}
