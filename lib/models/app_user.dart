import 'package:flutter/foundation.dart';

class AppUser {
  final String id;
  final String email;
  final String fullName;
  final String? gender;
  final int? age;
  final String? classLevel;
  final String? rollNumber;
  final String? matricGroup;
  final String? interGroup;
  final String role;
  final bool approved;
  final String mode;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    this.gender,
    this.age,
    this.classLevel,
    this.rollNumber,
    this.matricGroup,
    this.interGroup,
    required this.role,
    required this.approved,
    required this.mode,
    this.createdAt,
    this.updatedAt,
  });

  /// Create AppUser from Supabase map
  factory AppUser.fromMap(Map<String, dynamic> map) {
    try {
      return AppUser(
        id: map['id'] as String? ?? '',
        email: map['email'] as String? ?? '',
        fullName: map['full_name'] as String? ?? 'Unknown',
        gender: map['gender'] as String?,
        age: map['age'] as int?,
        classLevel: map['class_level'] as String?,
        rollNumber: map['roll_number'] as String?,
        matricGroup: map['matric_group'] as String?,
        interGroup: map['inter_group'] as String?,
        role: map['role'] as String? ?? 'student',
        approved: (map['approved'] as bool?) ?? false,
        mode: map['mode'] as String? ?? 'graded',
        createdAt: map['created_at'] != null
            ? DateTime.tryParse(map['created_at'] as String)
            : null,
        updatedAt: map['updated_at'] != null
            ? DateTime.tryParse(map['updated_at'] as String)
            : null,
      );
    } catch (e) {
      debugPrint('[AppUser] Error parsing from map: $e');
      return AppUser(
        id: map['id'] as String? ?? '',
        email: map['email'] as String? ?? '',
        fullName: 'Unknown',
        role: 'student',
        approved: false,
        mode: 'graded',
      );
    }
  }

  /// Convert AppUser to map for storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'gender': gender,
      'age': age,
      'class_level': classLevel,
      'roll_number': rollNumber,
      'matric_group': matricGroup,
      'inter_group': interGroup,
      'role': role,
      'approved': approved,
      'mode': mode,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  /// Create a copy with optional field overrides
  AppUser copyWith({
    String? id,
    String? email,
    String? fullName,
    String? gender,
    int? age,
    String? classLevel,
    String? rollNumber,
    String? matricGroup,
    String? interGroup,
    String? role,
    bool? approved,
    String? mode,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AppUser(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      gender: gender ?? this.gender,
      age: age ?? this.age,
      classLevel: classLevel ?? this.classLevel,
      rollNumber: rollNumber ?? this.rollNumber,
      matricGroup: matricGroup ?? this.matricGroup,
      interGroup: interGroup ?? this.interGroup,
      role: role ?? this.role,
      approved: approved ?? this.approved,
      mode: mode ?? this.mode,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Check if user is approved for access
  bool get canAccessApp => approved;

  /// Check if user is a student
  bool get isStudent => role == 'student';

  /// Check if user is a teacher
  bool get isTeacher => role == 'teacher';

  /// Check if user is in graded mode
  bool get isGraded => mode == 'graded';

  /// Get display name
  String get displayName => fullName.isNotEmpty ? fullName : email;

  @override
  String toString() =>
      'AppUser(id: $id, email: $email, fullName: $fullName, role: $role, '
      'classLevel: $classLevel, matricGroup: $matricGroup, interGroup: $interGroup)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppUser &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          email == other.email;

  @override
  int get hashCode => id.hashCode ^ email.hashCode;
}
