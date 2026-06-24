import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../services/voice_assistant_mixin.dart';
import '../services/voice_command_parser.dart';
import '../models/registration_definitions.dart';
import 'login_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage>
    with RouteAware, VoiceAssistantMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _rollController = TextEditingController();
  final _ageController = TextEditingController();

  ClassLevel? _selectedClassLevel;
  Gender? _selectedGender;
  bool _isLoading = false;
  String? _errorMessage;

  // ── Voice ──────────────────────────────────────────────────────────────────

  @override
  Future<void> readPageContent() async {
    await voiceService.speak(
      'Registration page. '
      'Say "name is" followed by your full name. '
      'Say "email is" followed by your email. '
      'Say "password is" followed by your password. '
      'Say "roll number is" followed by your roll number. '
      'Say "age is" followed by your age. '
      'Say "class nine", "class ten", "class eleven", or "class twelve" to set your class. '
      'Say "male", "female", or "other" to set your gender. '
      'Say "register" to submit. '
      'Say "read" to hear these instructions again.',
    );
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    final c = command.toLowerCase();

    // ── Read instructions again ──
    if (VoiceCommandParser.isReadCommand(command)) {
      await readPageContent();
      return;
    }

    // ── Submit ──
    if (VoiceCommandParser.isRegisterCommand(command)) {
      await voiceService.speak('Submitting registration.');
      await _handleRegister();
      return;
    }

    // ── Field input ──
    final input = VoiceCommandParser.extractInputData(command);
    if (input != null) {
      switch (input['field']) {
        case 'name':
          // Capitalize each word of the name
          final name = _capitalize(input['value']!);
          _nameController.text = name;
          setState(() {});
          await voiceService.speak('Name set to $name.');
          return;

        case 'email':
          // STT often says "at" instead of @, "dot" instead of .
          final email = _normalizeEmail(input['value']!);
          _emailController.text = email;
          setState(() {});
          await voiceService.speak('Email set to $email.');
          return;

        case 'password':
          _passwordController.text = input['value']!;
          setState(() {});
          await voiceService.speak('Password set.');
          return;

        case 'roll':
          _rollController.text = input['value']!;
          setState(() {});
          await voiceService.speak('Roll number set to ${input['value']}.');
          return;

        case 'age':
          _ageController.text = input['value']!;
          setState(() {});
          await voiceService.speak('Age set to ${input['value']}.');
          return;

        case 'class':
          final cl = _classFromValue(input['value']!);
          if (cl != null) {
            setState(() => _selectedClassLevel = cl);
            await voiceService.speak('Class set to ${cl.label}.');
          }
          return;

        case 'gender':
          final g = _genderFromValue(input['value']!);
          if (g != null) {
            setState(() => _selectedGender = g);
            await voiceService.speak('Gender set to ${input['value']}.');
          }
          return;
      }
    }

    // ── Unknown ──
    await voiceService.speak(
      'Command not recognised. '
      'Say "read" to hear available commands.',
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  /// Capitalize first letter of each word
  String _capitalize(String s) {
    return s.split(' ').map((w) {
      if (w.isEmpty) return w;
      return w[0].toUpperCase() + w.substring(1).toLowerCase();
    }).join(' ');
  }

  /// Fix common STT mistakes in email addresses:
  ///   "at" → "@",  "dot" → ".",  spaces removed
  String _normalizeEmail(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'\s+at\s+'), '@')
        .replaceAll(RegExp(r'\s+dot\s+'), '.')
        .replaceAll(' ', '');
  }

  ClassLevel? _classFromValue(String value) {
    switch (value) {
      case 'class9':
        return ClassLevel.class9;
      case 'class10':
        return ClassLevel.class10;
      case 'class11':
        return ClassLevel.class11;
      case 'class12':
        return ClassLevel.class12;
      default:
        return null;
    }
  }

  Gender? _genderFromValue(String value) {
    switch (value.toLowerCase()) {
      case 'male':
        return Gender.male;
      case 'female':
        return Gender.female;
      case 'other':
        return Gender.other;
      default:
        return null;
    }
  }

  // ── Registration submit ────────────────────────────────────────────────────

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) {
      await voiceService.speak('Please fill in all required fields correctly.');
      return;
    }
    if (_selectedClassLevel == null) {
      setState(() => _errorMessage = 'Please select your class level.');
      await voiceService
          .speak('Please say your class level. For example, say class eleven.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final error = await SupabaseService.register(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
        fullName: _nameController.text.trim(),
        classLevel: _selectedClassLevel.toString(),
        rollNumber: _rollController.text.trim(),
        gender: _selectedGender?.label,
        age: int.tryParse(_ageController.text.trim()),
      );

      if (!mounted) return;

      if (error != null) {
        setState(() {
          _errorMessage = error;
          _isLoading = false;
        });
        await voiceService.speak('Registration failed. $error');
        return;
      }

      await voiceService.speak(
        'Registration successful. Please wait for admin approval before logging in.',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Registration successful! Please wait for admin approval.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unexpected error: $e';
        _isLoading = false;
      });
      await voiceService
          .speak('An unexpected error occurred. Please try again.');
    }
  }

  // ── Dispose ───────────────────────────────────────────────────────────────

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _rollController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  // ── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Registration'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          // Voice status indicator
          Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              voiceService.isListening
                  ? Icons.mic
                  : voiceService.isSpeaking
                      ? Icons.volume_up
                      : Icons.mic_off,
              color: voiceService.isListening
                  ? Colors.red
                  : voiceService.isSpeaking
                      ? Colors.yellow
                      : Colors.white70,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.volume_up),
            tooltip: 'Read commands',
            onPressed: readPageContent,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Create Your Account',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Your registration will be reviewed by an admin.',
                style: TextStyle(color: Colors.grey, fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    border: Border.all(color: Colors.red),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_errorMessage!,
                      style: const TextStyle(color: Colors.red, fontSize: 14)),
                ),

              // Full Name
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Full Name *',
                  hintText: 'Say: "name is Ahmed Ali"',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.person),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Full name is required';
                  }
                  if (v.length < 3) return 'Name must be at least 3 characters';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Email
              TextFormField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: 'Email *',
                  hintText: 'Say: "email is name at gmail dot com"',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.email),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Email is required';
                  if (!RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(v)) {
                    return 'Please enter a valid email address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Password
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Password *',
                  hintText: 'Say: "password is yourpassword"',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.lock),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Password is required';
                  if (v.length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Roll Number
              TextFormField(
                controller: _rollController,
                decoration: InputDecoration(
                  labelText: 'Roll Number *',
                  hintText: 'Say: "roll number is 12345"',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.confirmation_number),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Roll number is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Class Level
              DropdownButtonFormField<ClassLevel>(
                initialValue: _selectedClassLevel,
                decoration: InputDecoration(
                  labelText: 'Class Level *',
                  hintText: 'Say: "class nine / ten / eleven / twelve"',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.school),
                ),
                items: ClassLevel.values.map((level) {
                  return DropdownMenuItem(
                      value: level, child: Text(level.label));
                }).toList(),
                onChanged: (value) =>
                    setState(() => _selectedClassLevel = value),
                validator: (v) =>
                    v == null ? 'Please select your class level' : null,
              ),
              const SizedBox(height: 16),

              // Gender
              DropdownButtonFormField<Gender>(
                initialValue: _selectedGender,
                decoration: InputDecoration(
                  labelText: 'Gender (Optional)',
                  hintText: 'Say: "male", "female", or "other"',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.wc),
                ),
                items: Gender.values.map((gender) {
                  return DropdownMenuItem(
                      value: gender, child: Text(gender.label));
                }).toList(),
                onChanged: (value) => setState(() => _selectedGender = value),
              ),
              const SizedBox(height: 16),

              // Age
              TextFormField(
                controller: _ageController,
                decoration: InputDecoration(
                  labelText: 'Age (Optional)',
                  hintText: 'Say: "age is 17"',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  prefixIcon: const Icon(Icons.cake),
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v != null && v.isNotEmpty) {
                    final age = int.tryParse(v);
                    if (age == null || age < 5 || age > 100) {
                      return 'Please enter a valid age';
                    }
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Register button
              ElevatedButton(
                onPressed: _isLoading ? null : _handleRegister,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text('Register',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 16),

              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Already have an account? Login',
                    style: TextStyle(color: Colors.blue)),
              ),

              const SizedBox(height: 16),
              const Text('* Required fields',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
