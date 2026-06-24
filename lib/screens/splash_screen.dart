import 'package:flutter/material.dart';
import 'package:smart_ed/main.dart';
import '../services/supabase_service.dart';
import 'home_page.dart';
import 'login_page.dart';
import 'pending_approval_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _route();
  }

  Future<void> _route() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;

    final session = supabase.auth.currentSession;
    if (session == null) {
      _go(const LoginPage());
      return;
    }

    final user = await SupabaseService.getCurrentUser();
    if (user == null) {
      _go(const LoginPage());
      return;
    }

    if (!user.approved) {
      _go(const PendingApprovalPage());
      return;
    }

    _go(const HomePage());
  }

  void _go(Widget page) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/logo.png',
              height: 200,
              errorBuilder: (_, __, ___) => const Icon(Icons.school_rounded,
                  size: 120, color: Colors.blue),
            ),
            const SizedBox(height: 40),
            const CircularProgressIndicator(),
            const SizedBox(height: 20),
            const Text('Loading SmartED...'),
          ],
        ),
      ),
    );
  }
}
