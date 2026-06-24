class SpeechNormalizer {
  static String normalize(String input) {
    var s = input;

    s = s.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
    s = s.replaceAll(RegExp(r'`([^`]+)`'), r'$1');
    s = s.replaceAll(RegExp(r'(\*\*|__)([^*_]+)(\*\*|__)'), r'$2');
    s = s.replaceAll(RegExp(r'(\*|_)([^*_\n]+)(\*|_)'), r'$2');
    s = s.replaceAll(RegExp(r'^\s*[#>\-•·]+\s*', multiLine: true), '');
    s = s.replaceAll(RegExp(r'\|'), ',');

    s = s.replaceAll(RegExp(r'\$\$([\s\S]*?)\$\$'), r' $1 ');
    s = s.replaceAll(RegExp(r'\$([^\$]+)\$'), r' $1 ');
    s = s.replaceAll(RegExp(r'\\\(([\s\S]*?)\\\)'), r' $1 ');
    s = s.replaceAll(RegExp(r'\\\[([\s\S]*?)\\\]'), r' $1 ');

    final mathMap = <String, String>{
      r'\\sqrt': 'square root of',
      r'\\sum': 'sum of',
      r'\\int': 'integral of',
      r'\\pi': 'pi',
      r'\\theta': 'theta',
      r'\\alpha': 'alpha',
      r'\\beta': 'beta',
      r'\\gamma': 'gamma',
      r'\\Delta': 'delta',
      r'\\delta': 'delta',
      r'\\infty': 'infinity',
      r'\\leq': 'less than or equal to',
      r'\\geq': 'greater than or equal to',
      r'\\neq': 'not equal to',
      r'\\approx': 'approximately',
      r'\\times': 'times',
      r'\\cdot': 'times',
      r'\\div': 'divided by',
      r'\\pm': 'plus or minus',
      '√': 'square root of ',
      '∑': 'sum of ',
      '∫': 'integral of ',
      'π': 'pi ',
      '∞': 'infinity ',
      '≤': ' less than or equal to ',
      '≥': ' greater than or equal to ',
      '≠': ' not equal to ',
      '≈': ' approximately ',
      '×': ' times ',
      '÷': ' divided by ',
      '°': ' degrees ',
      '→': ' yields ',
      '⇌': ' equilibrium with ',
      '⇋': ' equilibrium with ',
    };
    mathMap.forEach((k, v) {
      s = s.replaceAll(RegExp(k), v);
    });

    s = s.replaceAllMapped(
      RegExp(r'\\frac\s*\{([^{}]+)\}\s*\{([^{}]+)\}'),
      (m) => '${m[1]} over ${m[2]}',
    );

    s = s.replaceAllMapped(
      RegExp(r'([a-zA-Z0-9\)\]])\s*\^\s*\{?\(?([^\}\)\s]+)\)?\}?'),
      (m) {
        final base = m[1]!;
        final exp = m[2]!;
        return '$base ${_powerWord(exp)}';
      },
    );

    s = s.replaceAllMapped(
      RegExp(r'\b([A-Z][a-z]?)(\d+)'),
      (m) => '${m[1]} ${m[2]}',
    );

    s = s.replaceAllMapped(
      RegExp(r'\b([a-zA-Z])\(([a-zA-Z])\)'),
      (m) => '${m[1]} of ${m[2]}',
    );

    s = s.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    return s;
  }

  static String _powerWord(String exp) {
    switch (exp.trim()) {
      case '2':
        return 'squared';
      case '3':
        return 'cubed';
      default:
        return 'to the power $exp';
    }
  }
}
