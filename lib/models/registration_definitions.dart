/// Punjab Board (Pakistan) academic registration definitions.
///
/// This file is intentionally framework-agnostic (no Flutter imports).
library;

// ============================================================================
// CLASS LEVEL DEFINITIONS
// ============================================================================

enum ClassLevel {
  class9,
  class10,
  class11,
  class12,
}

extension ClassLevelUi on ClassLevel {
  String get label => switch (this) {
        ClassLevel.class9 => 'Class 9 (SSC Part I)',
        ClassLevel.class10 => 'Class 10 (SSC Part II)',
        ClassLevel.class11 => 'Class 11 (HSSC Part I)',
        ClassLevel.class12 => 'Class 12 (HSSC Part II)',
      };

  bool get isMatric => this == ClassLevel.class9 || this == ClassLevel.class10;

  bool get isInter => this == ClassLevel.class11 || this == ClassLevel.class12;
}

// ============================================================================
// GENDER DEFINITIONS
// ============================================================================

enum Gender { male, female, other }

extension GenderUi on Gender {
  String get label => switch (this) {
        Gender.male => 'Male',
        Gender.female => 'Female',
        Gender.other => 'Other',
      };
}

// ============================================================================
// MATRIC GROUPS (Class 9 & 10)
// ============================================================================

enum MatricGroup {
  biology,
  computerScience,
  generalScience,
  arts,
}

extension MatricGroupUi on MatricGroup {
  String get label => switch (this) {
        MatricGroup.biology => 'Biology Group',
        MatricGroup.computerScience => 'Computer Science Group',
        MatricGroup.generalScience => 'General Science Group',
        MatricGroup.arts => 'Arts Group',
      };
}

// ============================================================================
// INTERMEDIATE GROUPS (Class 11 & 12)
// ============================================================================

enum InterGroup {
  fscPreMedical,
  fscPreEngineering,
  ics,
  fa,
  iCom,
}

extension InterGroupUi on InterGroup {
  String get label => switch (this) {
        InterGroup.fscPreMedical => 'FSc Pre-Medical',
        InterGroup.fscPreEngineering => 'FSc Pre-Engineering',
        InterGroup.ics => 'ICS',
        InterGroup.fa => 'FA',
        InterGroup.iCom => 'I.Com',
      };
}

// ============================================================================
// SUBJECT SLOT DEFINITIONS
// ============================================================================

/// A subject "slot" in UI: either fixed (one subject) or elective (choose from options).
sealed class SubjectSlot {
  const SubjectSlot();
}

class FixedSubjectSlot extends SubjectSlot {
  final String subject;
  const FixedSubjectSlot(this.subject);
}

class ElectiveSubjectSlot extends SubjectSlot {
  final String label;
  final List<String> options;
  const ElectiveSubjectSlot({
    required this.label,
    required this.options,
  });
}

class GroupDefinition {
  final String groupLabel;
  final List<SubjectSlot> subjectSlots;

  const GroupDefinition({
    required this.groupLabel,
    required this.subjectSlots,
  });
}

// ============================================================================
// COMMON SUBJECTS
// ============================================================================

/// Common compulsory subjects used across matric groups.
const List<String> _compulsoryMatric = <String>[
  'English',
  'Urdu',
  'Islamiat / Pak Studies',
];

/// Arts elective options for matric and intermediate.
const List<String> _artsElectives = <String>[
  'Civics',
  'Economics',
  'Education',
  'Islamiyat Elective',
  'History',
  'Geography',
  'Computer Science (Arts)',
  'General Science',
  'Home Economics',
  'Arabic',
  'Persian',
];

// ============================================================================
// MATRIC GROUP DEFINITIONS (Class 9 & 10)
// ============================================================================

GroupDefinition matricGroupDefinition(MatricGroup group) {
  switch (group) {
    case MatricGroup.biology:
      return GroupDefinition(
        groupLabel: group.label,
        subjectSlots: const [
          FixedSubjectSlot('Biology'),
          FixedSubjectSlot('Physics'),
          FixedSubjectSlot('Chemistry'),
          FixedSubjectSlot('Mathematics'),
          FixedSubjectSlot('English'),
          FixedSubjectSlot('Urdu'),
          FixedSubjectSlot('Islamiat / Pak Studies'),
        ],
      );
    case MatricGroup.computerScience:
      return GroupDefinition(
        groupLabel: group.label,
        subjectSlots: const [
          FixedSubjectSlot('Computer Science'),
          FixedSubjectSlot('Physics'),
          FixedSubjectSlot('Chemistry'),
          FixedSubjectSlot('Mathematics'),
          FixedSubjectSlot('English'),
          FixedSubjectSlot('Urdu'),
          FixedSubjectSlot('Islamiat / Pak Studies'),
        ],
      );
    case MatricGroup.generalScience:
      return GroupDefinition(
        groupLabel: group.label,
        subjectSlots: const [
          FixedSubjectSlot('General Science'),
          FixedSubjectSlot('Mathematics'),
          FixedSubjectSlot('English'),
          FixedSubjectSlot('Urdu'),
          FixedSubjectSlot('Islamiat / Pak Studies'),
        ],
      );
    case MatricGroup.arts:
      return GroupDefinition(
        groupLabel: group.label,
        subjectSlots: const [
          ElectiveSubjectSlot(label: 'Elective 1', options: _artsElectives),
          ElectiveSubjectSlot(label: 'Elective 2', options: _artsElectives),
          ElectiveSubjectSlot(label: 'Elective 3', options: _artsElectives),
          FixedSubjectSlot('English'),
          FixedSubjectSlot('Urdu'),
          FixedSubjectSlot('Islamiat / Pak Studies'),
        ],
      );
  }
}

// ============================================================================
// INTER GROUP COMPATIBILITY MAP
// ============================================================================

/// Allowed Inter groups strictly depend on Matric group.
const Map<MatricGroup, List<InterGroup>> allowedInterGroupsByMatric = {
  MatricGroup.biology: [InterGroup.fscPreMedical],
  MatricGroup.computerScience: [InterGroup.fscPreEngineering, InterGroup.ics],
  MatricGroup.generalScience: [InterGroup.ics, InterGroup.fa],
  MatricGroup.arts: [InterGroup.fa, InterGroup.iCom],
};

// ============================================================================
// INTER GROUP DEFINITIONS (Class 11 & 12)
// ============================================================================

/// Simple (scalable) mapping for Inter group → subjects.
///
/// Note: Punjab Board subject details vary; this keeps a clean structure and can be expanded.
GroupDefinition interGroupDefinition(
    InterGroup group, MatricGroup matricGroup) {
  // Subjects in 11th/12th depend strictly on Matric group (the allowed group list
  // already enforces that), and then on chosen Inter group.
  switch (group) {
    case InterGroup.fscPreMedical:
      return const GroupDefinition(
        groupLabel: 'FSc Pre-Medical',
        subjectSlots: [
          FixedSubjectSlot('Biology'),
          FixedSubjectSlot('Physics'),
          FixedSubjectSlot('Chemistry'),
          FixedSubjectSlot('English'),
          FixedSubjectSlot('Urdu'),
          FixedSubjectSlot('Islamiat / Pak Studies'),
        ],
      );
    case InterGroup.fscPreEngineering:
      return const GroupDefinition(
        groupLabel: 'FSc Pre-Engineering',
        subjectSlots: [
          FixedSubjectSlot('Mathematics'),
          FixedSubjectSlot('Physics'),
          FixedSubjectSlot('Chemistry'),
          FixedSubjectSlot('English'),
          FixedSubjectSlot('Urdu'),
          FixedSubjectSlot('Islamiat / Pak Studies'),
        ],
      );
    case InterGroup.ics:
      return const GroupDefinition(
        groupLabel: 'ICS',
        subjectSlots: [
          FixedSubjectSlot('Computer Science'),
          FixedSubjectSlot('Mathematics'),
          FixedSubjectSlot('Physics'),
          FixedSubjectSlot('English'),
          FixedSubjectSlot('Urdu'),
          FixedSubjectSlot('Islamiat / Pak Studies'),
        ],
      );
    case InterGroup.fa:
      // FA subjects depend on Matric group; keep it as elective slots for now.
      // You can later expand FA elective lists by board rules.
      return const GroupDefinition(
        groupLabel: 'FA',
        subjectSlots: [
          ElectiveSubjectSlot(label: 'Elective 1', options: _artsElectives),
          ElectiveSubjectSlot(label: 'Elective 2', options: _artsElectives),
          ElectiveSubjectSlot(label: 'Elective 3', options: _artsElectives),
          FixedSubjectSlot('English'),
          FixedSubjectSlot('Urdu'),
          FixedSubjectSlot('Islamiat / Pak Studies'),
        ],
      );
    case InterGroup.iCom:
      return const GroupDefinition(
        groupLabel: 'I.Com',
        subjectSlots: [
          FixedSubjectSlot('Principles of Accounting'),
          FixedSubjectSlot('Principles of Economics'),
          FixedSubjectSlot('Principles of Commerce'),
          FixedSubjectSlot('English'),
          FixedSubjectSlot('Urdu'),
          FixedSubjectSlot('Islamiat / Pak Studies'),
        ],
      );
  }
}

// ============================================================================
// HELPER EXTENSION FOR ENUM STRING CONVERSION
// ============================================================================

/// Convert enum name to readable format
extension EnumExtension on Enum {
  String get name {
    return toString().split('.').last;
  }

  String get displayName {
    final name = this.name;
    return name
        .replaceAllMapped(
          RegExp(r'([a-z])([A-Z])'),
          (match) => '${match.group(1)} ${match.group(2)}',
        )
        .replaceFirstMapped(
          RegExp(r'^[a-z]'),
          (match) => match.group(0)!.toUpperCase(),
        );
  }
}
