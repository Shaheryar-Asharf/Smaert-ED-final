import 'package:flutter/material.dart';
import '../models/chapter.dart';
import '../models/quiz.dart';
import '../services/supabase_service.dart';
import '../services/voice_assistant_mixin.dart';
import '../services/voice_command_parser.dart';
import '../widgets/global_fabs.dart';

class QuizPage extends StatefulWidget {
  final Chapter chapter;
  final String subjectName;

  const QuizPage({super.key, required this.chapter, required this.subjectName});

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage>
    with RouteAware, VoiceAssistantMixin {
  List<Quiz> _questions = [];
  bool _isLoading = true;
  int _currentIndex = 0;
  int? _selectedAnswer;
  int _score = 0;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _loadQuizzes();
  }

  Future<void> _loadQuizzes() async {
    final quizzes = await SupabaseService.fetchQuizzes(widget.chapter.id);
    if (mounted) {
      setState(() {
        _questions = quizzes;
        _isLoading = false;
      });
    }
  }

  @override
  Future<void> readPageContent() async {
    if (_isLoading) {
      await voiceService.speak('Loading quiz questions.');
      return;
    }
    if (_questions.isEmpty) {
      await voiceService.speak('No quiz questions available for this chapter.');
      return;
    }
    if (_completed) {
      await voiceService
          .speak('Quiz completed. Score: $_score out of ${_questions.length}. '
              'Say back to return to chapter.');
      return;
    }
    final q = _questions[_currentIndex];
    await voiceService
        .speak('Question ${_currentIndex + 1} of ${_questions.length}.');
    await voiceService.speak(q.question);
    for (int i = 0; i < q.options.length; i++) {
      await voiceService.speak('Option ${i + 1}: ${q.options[i]}.');
    }
    await voiceService
        .speak('Say the option number to select. Say next to confirm. '
            'Say read to hear the question again.');
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    final c = command.toLowerCase();

    if (VoiceCommandParser.isReadCommand(command)) {
      await readPageContent();
      return;
    }

    if (_completed || _questions.isEmpty) return;

    final q = _questions[_currentIndex];
    final num = VoiceCommandParser.extractChapterNumber(command);
    if (num != null && num >= 1 && num <= q.options.length) {
      setState(() => _selectedAnswer = num - 1);
      await voiceService.speak(
          'Selected option $num: ${q.options[num - 1]}. Say next to confirm.');
      return;
    }

    if (c.contains('next') || c.contains('submit') || c.contains('confirm')) {
      if (_selectedAnswer == null) {
        await voiceService.speak('Please select an option first.');
        return;
      }
      _advance();
      await readPageContent();
      return;
    }

    await voiceService
        .speak('Say a number to select an option or say next to confirm.');
  }

  void _advance() {
    if (_selectedAnswer == _questions[_currentIndex].correctAnswer) {
      setState(() => _score++);
    }
    if (_currentIndex < _questions.length - 1) {
      setState(() {
        _currentIndex++;
        _selectedAnswer = null;
      });
    } else {
      setState(() => _completed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
            title: const Text('Quiz'),
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(
            title: const Text('Quiz'),
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white),
        body: const Center(
            child: Text('No questions available for this chapter.')),
      );
    }
    return _completed ? _buildResultScreen() : _buildQuizScreen();
  }

  Widget _buildResultScreen() {
    final pct = ((_score / _questions.length) * 100).toStringAsFixed(0);
    return Scaffold(
      appBar: AppBar(
          title: const Text('Results'),
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.emoji_events, size: 100, color: Colors.amber),
            const SizedBox(height: 24),
            const Text('Quiz Completed!',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Text('$_score / ${_questions.length}',
                style: const TextStyle(fontSize: 32)),
            Text('$pct%',
                style: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue)),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 14)),
              child: const Text('Back to Chapter'),
            ),
          ],
        ),
      ),
      floatingActionButton: GlobalFABs(
          notesContextTitle:
              '${widget.subjectName} - Ch ${widget.chapter.number}'),
    );
  }

  Widget _buildQuizScreen() {
    final q = _questions[_currentIndex];
    return Scaffold(
      appBar: AppBar(
        title: Text('Quiz - Chapter ${widget.chapter.number}'),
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
              icon: const Icon(Icons.volume_up), onPressed: readPageContent),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(
              value: (_currentIndex + 1) / _questions.length,
              backgroundColor: Colors.grey[300],
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
            ),
            const SizedBox(height: 8),
            Text('Question ${_currentIndex + 1} of ${_questions.length}',
                style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 24),
            Text(q.question,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            ...List.generate(
              q.options.length,
              (i) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: OutlinedButton(
                  onPressed: () => setState(() => _selectedAnswer = i),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                    side: BorderSide(
                      color: _selectedAnswer == i ? Colors.blue : Colors.grey,
                      width: _selectedAnswer == i ? 2 : 1,
                    ),
                    backgroundColor: _selectedAnswer == i
                        ? Colors.blue.withValues(alpha: 0.1)
                        : Colors.white,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: _selectedAnswer == i
                            ? Colors.blue
                            : Colors.grey[300],
                        child: Text('${i + 1}',
                            style: TextStyle(
                                fontSize: 12,
                                color: _selectedAnswer == i
                                    ? Colors.white
                                    : Colors.black)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(q.options[i],
                              style: const TextStyle(fontSize: 16))),
                    ],
                  ),
                ),
              ),
            ),
            const Spacer(),
            ElevatedButton(
              onPressed: _selectedAnswer == null
                  ? null
                  : () {
                      _advance();
                      if (!_completed) setState(() {});
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: Text(
                _currentIndex == _questions.length - 1
                    ? 'Submit'
                    : 'Next Question',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
