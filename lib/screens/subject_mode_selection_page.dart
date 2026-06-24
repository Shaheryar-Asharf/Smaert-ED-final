import 'package:flutter/material.dart';
import 'subject_detail_page.dart';
import '../models/subject.dart';
import '../services/voice_assistant_mixin.dart';
import '../services/voice_command_parser.dart';

class SubjectModeSelectionPage extends StatefulWidget {
  final String subjectName;
  final Subject course;

  const SubjectModeSelectionPage({
    super.key,
    required this.subjectName,
    required this.course,
  });

  @override
  State<SubjectModeSelectionPage> createState() =>
      _SubjectModeSelectionPageState();
}

class _SubjectModeSelectionPageState extends State<SubjectModeSelectionPage>
    with RouteAware, VoiceAssistantMixin {
  @override
  Future<void> readPageContent() async {
    await voiceService.speak(widget.subjectName);
    await voiceService
        .speak('Do you want to study this subject as Graded or Ungraded?');
    await voiceService.speak('Say Graded or Ungraded.');
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    if (VoiceCommandParser.isGradedCommand(command)) {
      await voiceService.speak('Graded mode selected.');
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SubjectDetailPage(
              subject: widget.course,
              isGraded: true,
            ),
          ),
        );
      }
      return;
    }

    if (VoiceCommandParser.isUngradedCommand(command)) {
      await voiceService.speak('Ungraded mode selected.');
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SubjectDetailPage(
              subject: widget.course,
              isGraded: false,
            ),
          ),
        );
      }
      return;
    }

    await voiceService.speak('Please say Graded or Ungraded.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.subjectName),
        backgroundColor: widget.course.color,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.school, size: 80, color: widget.course.color),
              const SizedBox(height: 32),
              const Text(
                'How do you want to study?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SubjectDetailPage(
                        subject: widget.course,
                        isGraded: true,
                      ),
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.course.color,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Graded',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SubjectDetailPage(
                        subject: widget.course,
                        isGraded: false,
                      ),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: widget.course.color,
                    side: BorderSide(color: widget.course.color, width: 2),
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Ungraded',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
