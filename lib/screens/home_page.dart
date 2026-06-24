import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/subject.dart';
import '../services/supabase_service.dart';
import '../services/voice_assistant_mixin.dart';
import '../services/voice_command_parser.dart';
import '../widgets/global_fabs.dart';
import 'subject_detail_page.dart';
import 'login_page.dart';
import 'notes_page.dart';
import 'ocr_reader_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with RouteAware, VoiceAssistantMixin {
  AppUser? _user;
  List<Subject> _subjects = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final user = await SupabaseService.getCurrentUser();
    if (user == null) return;
    final subjects = await SupabaseService.fetchStudentSubjects(user.id);
    if (mounted) {
      setState(() {
        _user = user;
        _subjects = subjects;
        _isLoading = false;
      });
    }
  }

  @override
  Future<void> readPageContent() async {
    if (_isLoading) {
      await voiceService.speak('Loading your dashboard, please wait.');
      return;
    }
    await voiceService.speak('Dashboard. Welcome ${_user?.fullName ?? ''}.');
    if (_subjects.isEmpty) {
      await voiceService.speak('No subjects assigned yet.');
    } else {
      final names = _subjects.map((s) => s.name).join(', ');
      await voiceService.speak('Your subjects are: $names.');
      await voiceService.speak('Say open followed by a subject name. '
          'Say O C R to open the camera reader. '
          'Say notes for your notes. '
          'Say logout to sign out. '
          'Say read to hear this again.');
    }
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    final c = command.toLowerCase();

    // Read
    if (VoiceCommandParser.isReadCommand(command)) {
      await readPageContent();
      return;
    }

    // Open subject — by name or "open …"
    final name = VoiceCommandParser.extractSubjectName(
      command,
      _subjects.map((s) => s.name).toList(),
    );
    if (name != null) {
      final subject = _subjects.firstWhere((s) => s.name == name);
      await readNavigation(name);
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SubjectDetailPage(
              subject: subject,
              isGraded: _user?.isGraded ?? true,
            ),
          ),
        );
      }
      return;
    }

    // Notes
    if (c.contains('notes') || c.contains('note')) {
      await readNavigation('Notes');
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => const NotesPage(courseName: 'All Subjects')),
        );
      }
      return;
    }

    // OCR
    if (c.contains('ocr') ||
        c.contains('camera') ||
        c.contains('scan') ||
        c.contains('reader')) {
      await readNavigation('OCR Reader');
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const OCRReaderPage()),
        );
      }
      return;
    }

    // Logout
    if (c.contains('logout') ||
        c.contains('sign out') ||
        c.contains('log out')) {
      await voiceService.speak('Logging out.');
      await SupabaseService.logout();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
      }
      return;
    }

    await voiceService
        .speak('Command not recognised. Say read to hear available commands.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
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
                      ? Colors.yellow
                      : Colors.white70,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.volume_up),
            onPressed: readPageContent,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await SupabaseService.logout();
              if (mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                );
              }
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStudentCard(),
                  const SizedBox(height: 16),
                  _buildOCRCard(),
                  const SizedBox(height: 16),
                  _buildVoiceHintCard(),
                  const SizedBox(height: 24),
                  _buildSubjectsGrid(),
                ],
              ),
            ),
      floatingActionButton: const GlobalFABs(notesContextTitle: 'All Subjects'),
    );
  }

  Widget _buildOCRCard() {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const OCRReaderPage()),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child:
                    const Icon(Icons.camera_alt, size: 36, color: Colors.green),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('OCR Reader',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('Point camera at any text to read it aloud',
                        style: TextStyle(
                            fontSize: 13, color: Colors.grey.shade600)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios,
                  size: 16, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStudentCard() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 35,
              backgroundColor: Colors.blue,
              child: Icon(Icons.person, size: 35, color: Colors.white),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_user?.fullName ?? '',
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                  Text('Roll: ${_user?.rollNumber ?? ''}',
                      style: const TextStyle(color: Colors.grey)),
                  Text('Class: ${_user?.classLevel ?? ''}',
                      style: const TextStyle(color: Colors.grey)),
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _user?.isGraded == true
                          ? Colors.green.shade100
                          : Colors.orange.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _user?.isGraded == true ? 'Graded Mode' : 'Ungraded Mode',
                      style: TextStyle(
                        fontSize: 12,
                        color: _user?.isGraded == true
                            ? Colors.green.shade700
                            : Colors.orange.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVoiceHintCard() {
    return Card(
      color: Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.mic, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                Text('Voice Commands',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '• "Open [subject name]"\n'
              '• "OCR reader" or "camera"\n'
              '• "Notes"\n'
              '• "Logout"\n'
              '• "Read" — hear commands again',
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubjectsGrid() {
    if (_subjects.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            children: [
              Icon(Icons.book_outlined, size: 80, color: Colors.grey),
              SizedBox(height: 16),
              Text('No subjects assigned yet.',
                  style: TextStyle(color: Colors.grey, fontSize: 16)),
              Text('Please contact your admin.',
                  style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('My Subjects',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 1.4,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: _subjects.length,
          itemBuilder: (_, i) => _buildSubjectCard(_subjects[i]),
        ),
      ],
    );
  }

  Widget _buildSubjectCard(Subject subject) {
    return Card(
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SubjectDetailPage(
              subject: subject,
              isGraded: _user?.isGraded ?? true,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.book, color: subject.color, size: 32),
              const SizedBox(height: 8),
              Text(subject.name,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              Text(subject.classLevel,
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }
}
