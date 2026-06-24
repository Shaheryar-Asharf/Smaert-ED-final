import 'package:flutter/foundation.dart';
import 'package:smart_ed/main.dart';
import '../models/app_user.dart';
import '../models/subject.dart';
import '../models/chapter.dart';
import '../models/quiz.dart';

class SupabaseService {
  // ── Auth ────────────────────────────────────────────────────────────────

  static Future<AppUser?> getCurrentUser() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return null;
    try {
      final row =
          await supabase.from('users').select().eq('id', uid).maybeSingle();
      if (row == null) return null;
      return AppUser.fromMap(row);
    } catch (e) {
      debugPrint('[SupabaseService] getCurrentUser error: $e');
      return null;
    }
  }

  /// Register a new student.
  /// Returns null on success, or a human-readable error string on failure.
  static Future<String?> register({
    required String email,
    required String password,
    required String fullName,
    required String classLevel,
    required String rollNumber,
    String? gender,
    int? age,
  }) async {
    debugPrint('[register] ── START ──────────────────────────────────');
    debugPrint('[register] email=$email fullName=$fullName class=$classLevel');

    // ── Step 1: Create auth user ─────────────────────────────────────────
    debugPrint('[register] Step 1: calling supabase.auth.signUp …');

    dynamic res;
    try {
      res = await supabase.auth.signUp(
        email: email,
        password: password,
        data: {
          'full_name': fullName,
          'class_level': classLevel,
          'roll_number': rollNumber,
          'role': 'student',
          if (gender != null) 'gender': gender,
          if (age != null) 'age': age.toString(),
        },
      );
    } catch (e) {
      // Print the RAW exception so we know exactly what Supabase said
      debugPrint('[register] signUp threw: $e');
      debugPrint('[register] signUp exception type: ${e.runtimeType}');
      return _friendlyAuthError(e.toString());
    }

    debugPrint('[register] signUp response received');
    debugPrint('[register]   user     = ${res.user}');
    debugPrint('[register]   session  = ${res.session}');

    if (res.user == null) {
      // This happens when email confirmation is required — Supabase returns
      // a user object only after confirmation. Treat it as success and tell
      // the user to check their email.
      debugPrint(
          '[register] user is null — email confirmation probably required');
      return null; // caller will show pending approval screen
    }

    final userId = res.user!.id;
    debugPrint('[register] Auth user created: $userId');

    // ── Step 2: Give the DB trigger time to create the users row ─────────
    debugPrint('[register] Step 2: waiting 2 s for trigger …');
    await Future.delayed(const Duration(seconds: 2));

    // ── Step 3: Upsert users row ──────────────────────────────────────────
    // Using upsert + onConflict:'id' so it never errors whether the trigger
    // already ran or not.
    debugPrint('[register] Step 3: upserting users row …');
    try {
      await supabase.from('users').upsert(
        {
          'id': userId,
          'email': email,
          'full_name': fullName,
          'role': 'student',
          'approved': false,
          'mode': 'graded',
          'class_level': classLevel,
          'roll_number': rollNumber,
          if (gender != null) 'gender': gender,
          if (age != null) 'age': age,
        },
        onConflict: 'id',
      );
      debugPrint('[register] users row upserted ✅');
    } catch (upsertErr) {
      // Non-fatal — auth succeeded, the row may already exist from the trigger.
      // Log the full error so we can diagnose RLS issues in debug output.
      debugPrint('[register] upsert warning (non-fatal): $upsertErr');
      debugPrint('[register] upsert error type: ${upsertErr.runtimeType}');
    }

    debugPrint('[register] ── SUCCESS ─────────────────────────────────');
    return null; // success
  }

  /// Converts a raw Supabase/network exception string into a user-friendly
  /// message. Also prints the raw error so it is visible in debug logs.
  static String _friendlyAuthError(String raw) {
    debugPrint('[register] raw error string: "$raw"');

    final lower = raw.toLowerCase();

    if (lower.contains('user already registered') ||
        lower.contains('already registered') ||
        lower.contains('email already') ||
        lower.contains('already been registered') ||
        (lower.contains('duplicate') && lower.contains('email'))) {
      return 'This email is already registered. Please log in instead.';
    }
    if (lower.contains('invalid email') || lower.contains('valid email')) {
      return 'Please enter a valid email address.';
    }
    if (lower.contains('password') &&
        (lower.contains('6') ||
            lower.contains('weak') ||
            lower.contains('short'))) {
      return 'Password must be at least 6 characters.';
    }
    if (lower.contains('network') ||
        lower.contains('socket') ||
        lower.contains('connection') ||
        lower.contains('timeout')) {
      return 'Network error. Please check your internet connection and try again.';
    }
    if (lower.contains('email not confirmed') || lower.contains('confirm')) {
      return 'Please check your email and confirm your address before logging in.';
    }
    if (lower.contains('signups not allowed') ||
        lower.contains('signup disabled')) {
      return 'Registrations are currently disabled. Please contact the admin.';
    }

    // Show the actual Supabase message — strips boilerplate wrapper text
    // so the developer can read it clearly on screen during testing.
    final cleaned = raw
        .replaceAll(RegExp(r'AuthException\s*\(\s*message:\s*'), '')
        .replaceAll(RegExp(r',\s*statusCode:.*'), '')
        .replaceAll(')', '')
        .trim();

    return 'Registration failed: $cleaned';
  }

  // ── Login ────────────────────────────────────────────────────────────────

  static Future<AppUser?> login(String email, String password) async {
    try {
      debugPrint('[login] signing in: $email');
      final res = await supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
      if (res.user == null) {
        debugPrint('[login] signIn returned null user');
        return null;
      }
      await Future.delayed(const Duration(milliseconds: 500));
      final user = await getCurrentUser();
      debugPrint('[login] result: ${user?.email ?? 'null'}');
      return user;
    } catch (e) {
      debugPrint('[login] error: $e');
      return null;
    }
  }

  // ── Logout ───────────────────────────────────────────────────────────────

  static Future<void> logout() async {
    try {
      await supabase.auth.signOut();
    } catch (e) {
      debugPrint('[logout] error: $e');
    }
  }

  // ── Update profile ───────────────────────────────────────────────────────

  static Future<bool> updateUserProfile({
    required String userId,
    String? fullName,
    int? age,
    String? gender,
    String? rollNumber,
    String? classLevel,
    String? matricGroup,
    String? interGroup,
  }) async {
    try {
      final updates = <String, dynamic>{
        'updated_at': DateTime.now().toIso8601String(),
      };
      if (fullName != null) updates['full_name'] = fullName;
      if (age != null) updates['age'] = age;
      if (gender != null) updates['gender'] = gender;
      if (rollNumber != null) updates['roll_number'] = rollNumber;
      if (classLevel != null) updates['class_level'] = classLevel;
      if (matricGroup != null) updates['matric_group'] = matricGroup;
      if (interGroup != null) updates['inter_group'] = interGroup;

      await supabase.from('users').update(updates).eq('id', userId);
      return true;
    } catch (e) {
      debugPrint('[updateUserProfile] error: $e');
      return false;
    }
  }

  // ── Subjects ─────────────────────────────────────────────────────────────

  static Future<List<Subject>> fetchStudentSubjects(String studentId) async {
    try {
      final rows = await supabase
          .from('student_subjects')
          .select('subjects(*)')
          .eq('student_id', studentId);
      return (rows as List)
          .map((r) => Subject.fromMap(r['subjects'] as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[fetchStudentSubjects] error: $e');
      return [];
    }
  }

  // ── Chapters ─────────────────────────────────────────────────────────────

  static Future<List<Chapter>> fetchChapters(int subjectId) async {
    try {
      final rows = await supabase
          .from('chapters')
          .select()
          .eq('subject_id', subjectId)
          .order('chapter_number', ascending: true);
      return (rows as List).map((r) => Chapter.fromMap(r)).toList();
    } catch (e) {
      debugPrint('[fetchChapters] error: $e');
      return [];
    }
  }

  // ── Quizzes ──────────────────────────────────────────────────────────────

  static Future<List<Quiz>> fetchQuizzes(int chapterId) async {
    try {
      final rows =
          await supabase.from('quizzes').select().eq('chapter_id', chapterId);
      return (rows as List).map((r) => Quiz.fromMap(r)).toList();
    } catch (e) {
      debugPrint('[fetchQuizzes] error: $e');
      return [];
    }
  }
}
