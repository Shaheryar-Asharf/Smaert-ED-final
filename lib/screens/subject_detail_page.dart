import 'package:flutter/material.dart';
import '../models/subject.dart';
import '../models/chapter.dart';
import '../services/supabase_service.dart';
import '../services/voice_assistant_mixin.dart';
import '../services/voice_command_parser.dart';
import '../widgets/global_fabs.dart';
import 'chapter_detail_page.dart';
import 'notes_page.dart';

class SubjectDetailPage extends StatefulWidget {
  final Subject subject;
  final bool isGraded;
  const SubjectDetailPage(
      {super.key, required this.subject, required this.isGraded});

  @override
  State<SubjectDetailPage> createState() => _SubjectDetailPageState();
}

class _SubjectDetailPageState extends State<SubjectDetailPage>
    with RouteAware, VoiceAssistantMixin {
  List<Chapter> _chapters = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadChapters();
  }

  Future<void> _loadChapters() async {
    final chapters = await SupabaseService.fetchChapters(widget.subject.id);
    if (mounted) {
      setState(() {
        _chapters = chapters;
        _isLoading = false;
      });
    }
  }

  @override
  Future<void> readPageContent() async {
    await voiceService.speak(widget.subject.name);
    if (_isLoading) {
      await voiceService.speak('Loading chapters.');
      return;
    }
    if (_chapters.isEmpty) {
      await voiceService.speak('No chapters available.');
      return;
    }
    await voiceService.speak('${_chapters.length} chapters available.');
    await voiceService.speak(
        'Say a chapter number to open it. Say notes. Say back to go back.');
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    final c = command.toLowerCase();

    if (VoiceCommandParser.isReadCommand(command)) {
      await readPageContent();
      return;
    }

    if (c.contains('note')) {
      await readNavigation('Notes');
      if (mounted) {
        Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => NotesPage(courseName: widget.subject.name)));
      }
      return;
    }

    final num = VoiceCommandParser.extractChapterNumber(command);
    if (num != null) {
      if (_isLoading) {
        await voiceService.speak('Still loading. Please wait.');
        return;
      }
      if (num < 1 || num > _chapters.length) {
        await voiceService.speak(
            'Chapter $num not found. There are ${_chapters.length} chapters.');
        return;
      }
      final ch = _chapters[num - 1];
      await voiceService.speak('Opening chapter $num. ${ch.title}.');
      if (mounted) {
        Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChapterDetailPage(
                chapter: ch,
                subjectName: widget.subject.name,
                courseColor: widget.subject.color,
                isGraded: widget.isGraded,
              ),
            ));
      }
      return;
    }

    await voiceService.speak(
        'Command not recognised. Say a chapter number, notes, or read for help.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.subject.name),
        backgroundColor: widget.subject.color,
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
              )),
          IconButton(
              icon: const Icon(Icons.volume_up), onPressed: readPageContent),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _chapters.isEmpty
              ? const Center(
                  child: Text('No chapters available.',
                      style: TextStyle(color: Colors.grey)))
              : _buildGrid(),
      floatingActionButton: GlobalFABs(notesContextTitle: widget.subject.name),
    );
  }

  Widget _buildGrid() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.book, color: widget.subject.color, size: 22),
            const SizedBox(width: 8),
            Text('${_chapters.length} Chapters',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 16),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.1),
              itemCount: _chapters.length,
              itemBuilder: (_, i) => _buildCard(_chapters[i]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(Chapter chapter) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChapterDetailPage(
                  chapter: chapter,
                  subjectName: widget.subject.name,
                  courseColor: widget.subject.color,
                  isGraded: widget.isGraded),
            )),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: widget.subject.color,
                child: Text('${chapter.number}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => voiceService
                    .speak('Chapter ${chapter.number}. ${chapter.title}.'),
                child: Icon(Icons.volume_up,
                    color: widget.subject.color, size: 22),
              ),
            ]),
            const SizedBox(height: 12),
            Text(chapter.title,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            const Spacer(),
            Text(
                chapter.content.length > 50
                    ? '${chapter.content.substring(0, 50)}...'
                    : chapter.content,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ]),
        ),
      ),
    );
  }
}
