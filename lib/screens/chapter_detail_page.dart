import 'package:flutter/material.dart';
import '../models/chapter.dart';
import '../services/voice_assistant_mixin.dart';
import '../services/voice_command_parser.dart';
import '../widgets/global_fabs.dart';
import 'slide_view_page.dart';
import 'quiz_page.dart';
import 'notes_page.dart';

class ChapterDetailPage extends StatefulWidget {
  final Chapter chapter;
  final String subjectName;
  final Color courseColor;
  final bool isGraded;

  const ChapterDetailPage({
    super.key,
    required this.chapter,
    required this.subjectName,
    required this.courseColor,
    required this.isGraded,
  });

  @override
  State<ChapterDetailPage> createState() => _ChapterDetailPageState();
}

class _ChapterDetailPageState extends State<ChapterDetailPage>
    with RouteAware, VoiceAssistantMixin {
  @override
  Future<void> readPageContent() async {
    await voiceService
        .speak('Chapter ${widget.chapter.number}. ${widget.chapter.title}.');
    await voiceService.speak('Say start learning to read the content. '
        '${widget.isGraded ? 'Say take quiz to open the quiz. ' : ''}'
        'Say notes for your notes. '
        'Say read to hear this again. '
        'Say back to go back.');
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    final c = command.toLowerCase();

    if (VoiceCommandParser.isReadCommand(command)) {
      await readPageContent();
      return;
    }

    // Quiz before start-learning — "start quiz" must not open slides.
    if (VoiceCommandParser.isQuizCommand(command)) {
      if (!widget.isGraded) {
        await voiceService.speak('Quizzes are disabled in ungraded mode.');
        return;
      }
      await readNavigation('Quiz');
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => QuizPage(
              chapter: widget.chapter,
              subjectName: widget.subjectName,
            ),
          ),
        );
      }
      return;
    }

    if (VoiceCommandParser.isStartLearningCommand(command)) {
      await readNavigation('Content');
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SlideViewPage(
              chapter: widget.chapter,
              courseColor: widget.courseColor,
            ),
          ),
        );
      }
      return;
    }

    if (c.contains('notes') || c.contains('note')) {
      await readNavigation('Notes');
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => NotesPage(
              courseName:
                  '${widget.subjectName} - Chapter ${widget.chapter.number}',
            ),
          ),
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
        title: Text('Chapter ${widget.chapter.number}'),
        backgroundColor: widget.courseColor,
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
              icon: const Icon(Icons.volume_up), onPressed: readPageContent),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.chapter.title,
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(widget.subjectName,
                      style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SlideViewPage(
                                chapter: widget.chapter,
                                courseColor: widget.courseColor,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Start Learning'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: widget.courseColor,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                      if (widget.isGraded) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => QuizPage(
                                  chapter: widget.chapter,
                                  subjectName: widget.subjectName,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.quiz),
                            label: const Text('Take Quiz'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: widget.courseColor.withValues(alpha: 0.07),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.mic, color: widget.courseColor),
                      const SizedBox(width: 8),
                      Text('Voice Commands',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: widget.courseColor)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '• "Start learning"\n'
                    '• "Take quiz"\n'
                    '• "Notes"\n'
                    '• "Read" — hear commands again\n'
                    '• "Back" — go back',
                    style: TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: widget.courseColor,
                child: Text('${widget.chapter.number}',
                    style: const TextStyle(color: Colors.white)),
              ),
              title: Text(widget.chapter.title),
              subtitle: Text(
                widget.chapter.content.length > 80
                    ? '${widget.chapter.content.substring(0, 80)}...'
                    : widget.chapter.content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.play_arrow),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SlideViewPage(
                      chapter: widget.chapter,
                      courseColor: widget.courseColor,
                    ),
                  ),
                ),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SlideViewPage(
                    chapter: widget.chapter,
                    courseColor: widget.courseColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: GlobalFABs(
        notesContextTitle:
            '${widget.subjectName} - Chapter ${widget.chapter.number}',
      ),
    );
  }
}
