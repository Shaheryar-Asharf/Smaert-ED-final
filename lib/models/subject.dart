import 'package:flutter/material.dart';

class Subject {
  final int id;
  final String name;
  final String classLevel;
  final Color color;

  Subject({
    required this.id,
    required this.name,
    required this.classLevel,
    required this.color,
  });

  factory Subject.fromMap(Map<String, dynamic> m) {
    return Subject(
      id: m['id'] as int,
      name: m['name'] as String,
      classLevel: m['class_level'] as String,
      color: _colorFromHex(m['color'] as String? ?? '#2196F3'),
    );
  }

  static Color _colorFromHex(String hex) {
    final h = hex.replaceAll('#', '');
    return Color(int.parse('FF$h', radix: 16));
  }
}
