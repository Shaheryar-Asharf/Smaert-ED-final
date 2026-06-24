import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../services/voice_assistant_mixin.dart';
import '../services/voice_command_parser.dart';
import 'home_page.dart';
import 'register_page.dart';
import 'pending_approval_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with RouteAware, VoiceAssistantMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  Future<void> readPageContent() async {
    await voiceService.speak('Login page. '
        'Say "email is" followed by your email, '
        '"password is" followed by your password, '
        'then say "login" to sign in, or "register" to create an account.');
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    final c = command.toLowerCase();

    final inputData = VoiceCommandParser.extractInputData(command);
    if (inputData != null) {
      if (inputData['field'] == 'email') {
        _emailController.text = inputData['value']!;
        setState(() {});
        await voiceService.speak('Email set. Now say your password.');
        return;
      }
      if (inputData['field'] == 'password') {
        _passwordController.text = inputData['value']!;
        setState(() {});
        await voiceService.speak('Password set. Say login to continue.');
        return;
      }
    }

    if (VoiceCommandParser.isLoginCommand(command)) {
      await _handleLogin();
      return;
    }

    if (c.contains('register') || c.contains('sign up')) {
      await readNavigation('Register');
      if (mounted) {
        Navigator.push(
            context, MaterialPageRoute(builder: (_) => const RegisterPage()));
      }
      return;
    }

    if (VoiceCommandParser.isReadCommand(command)) {
      await readPageContent();
      return;
    }

    await voiceService.speak(
        'Command not recognised. Say email is, password is, login, or register.');
  }

  Future<void> _handleLogin() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      await voiceService.speak('Please enter your email and password.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final user = await SupabaseService.login(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );

      if (!mounted) return;

      if (user == null) {
        setState(() {
          _errorMessage = 'Invalid email or password.';
          _isLoading = false;
        });
        await voiceService
            .speak('Login failed. Please check your credentials.');
        return;
      }

      if (!user.approved) {
        Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (_) => const PendingApprovalPage()));
        return;
      }

      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const HomePage()));
    } catch (e) {
      setState(() {
        _errorMessage = 'Login failed. Please try again.';
        _isLoading = false;
      });
      await voiceService.speak('Login failed. Please try again.');
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SmartED Login'),
        actions: [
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
                      ? Colors.blue
                      : Colors.grey,
            ),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                Image.asset('assets/images/logo.png',
                    height: 200,
                    errorBuilder: (_, __, ___) => const Icon(
                        Icons.school_rounded,
                        size: 80,
                        color: Colors.blue)),
                const SizedBox(height: 24),
                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(_errorMessage!,
                        style: const TextStyle(color: Colors.red)),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.email),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Enter your email' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  obscureText: !_isPasswordVisible,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(_isPasswordVisible
                          ? Icons.visibility
                          : Icons.visibility_off),
                      onPressed: () => setState(
                          () => _isPasswordVisible = !_isPasswordVisible),
                    ),
                  ),
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Enter your password' : null,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Login', style: TextStyle(fontSize: 18)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Don't have an account? "),
                    TextButton(
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const RegisterPage())),
                      child: const Text('Register'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
