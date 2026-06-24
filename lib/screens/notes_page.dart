import 'package:flutter/material.dart';
import '../widgets/global_fabs.dart';
import '../services/voice_assistant_mixin.dart';
import '../services/voice_command_parser.dart';

class NotesPage extends StatefulWidget {
  final String courseName;
  const NotesPage({super.key, required this.courseName});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> with RouteAware, VoiceAssistantMixin {
  final List<Map<String, String>> _notes = [];
  final TextEditingController _noteController = TextEditingController();
  int? _pendingDeleteIndex;

  @override
  Future<void> readPageContent() async {
    await voiceService.speak('Notes for ${widget.courseName}.');
    if (_notes.isEmpty) {
      await voiceService
          .speak('No notes yet. Say add note to create your first note.');
    } else {
      await voiceService.speak('You have ${_notes.length} notes. '
          'Say add note to add more. '
          'Say delete note followed by the number to delete. '
          'Say read note followed by the number to hear a note. '
          'Say read to hear this again. '
          'Say back to go back.');
    }
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    final c = command.toLowerCase();

    if (VoiceCommandParser.isReadCommand(command) && !c.contains('note')) {
      await readPageContent();
      return;
    }

    // Pending delete confirmation
    if (_pendingDeleteIndex != null) {
      if (c.contains('yes') || c.contains('confirm') || c.contains('delete')) {
        final idx = _pendingDeleteIndex!;
        _pendingDeleteIndex = null;
        setState(() => _notes.removeAt(idx));
        await voiceService.speak('Note deleted.');
        return;
      }
      if (c.contains('no') || c.contains('cancel')) {
        _pendingDeleteIndex = null;
        await voiceService.speak('Deletion cancelled.');
        return;
      }
      await voiceService.speak('Say yes to confirm deletion or no to cancel.');
      return;
    }

    // Add note
    if (c.contains('add note') ||
        c.contains('new note') ||
        c.contains('create note')) {
      await readAction('Opening add note dialog.');
      if (mounted) _showAddNoteDialog();
      return;
    }

    // Read note <number>
    if (c.contains('read note') || c.contains('hear note')) {
      final num = VoiceCommandParser.extractChapterNumber(command);
      if (num != null && num >= 1 && num <= _notes.length) {
        await voiceService.speak('Note $num: ${_notes[num - 1]['text']}');
      } else {
        await voiceService.speak(
            'Please say a valid note number between 1 and ${_notes.length}.');
      }
      return;
    }

    // Delete note <number>
    if (c.contains('delete') || c.contains('remove')) {
      if (_notes.isEmpty) {
        await voiceService.speak('There are no notes to delete.');
        return;
      }
      final num = VoiceCommandParser.extractChapterNumber(command);
      if (num != null && num >= 1 && num <= _notes.length) {
        _pendingDeleteIndex = num - 1;
        final preview = _notes[num - 1]['text']!;
        final snippet =
            preview.length > 40 ? '${preview.substring(0, 40)}...' : preview;
        await voiceService
            .speak('Are you sure you want to delete note $num: "$snippet"? '
                'Say yes to confirm or no to cancel.');
        return;
      } else {
        await voiceService.speak(
            'Please say a valid note number between 1 and ${_notes.length}.');
        return;
      }
    }

    await voiceService
        .speak('Command not recognised. Say read to hear available commands.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.courseName} Notes'),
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
            icon: const Icon(Icons.add),
            tooltip: 'Add Note',
            onPressed: () async {
              await readAction('Add note.');
              if (mounted) _showAddNoteDialog();
            },
          ),
        ],
      ),
      body: _notes.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.note_add, size: 80, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('No notes yet',
                      style: TextStyle(fontSize: 18, color: Colors.grey)),
                  SizedBox(height: 8),
                  Text('Tap + or say "add note"',
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _notes.length,
              itemBuilder: (context, index) {
                final note = _notes[index];
                final isPendingDelete = _pendingDeleteIndex == index;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  color: isPendingDelete ? Colors.red.shade50 : null,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          isPendingDelete ? Colors.red : Colors.blue,
                      child: Text('${index + 1}',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                    title: Text(note['text']!),
                    subtitle: Text(note['date']!),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.volume_up),
                          onPressed: () async {
                            await voiceService
                                .speak('Note ${index + 1}: ${note['text']}');
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _confirmDeleteTap(index),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: GlobalFABs(notesContextTitle: widget.courseName),
    );
  }

  void _confirmDeleteTap(int index) {
    showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Note'),
        content:
            Text('Delete note ${index + 1}?\n\n"${_notes[index]['text']}"'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true) {
        setState(() => _notes.removeAt(index));
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Note deleted')));
      }
    });
  }

  void _showAddNoteDialog() {
    _noteController.clear();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add Note'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                hintText: 'Type your note here...',
                border: OutlineInputBorder(),
              ),
              maxLines: 5,
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              _noteController.clear();
              Navigator.pop(dialogContext);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final text = _noteController.text.trim();
              if (text.isNotEmpty) {
                setState(() {
                  _notes.add({
                    'text': text,
                    'date': DateTime.now().toIso8601String().split('T')[0],
                  });
                });
                _noteController.clear();
                Navigator.pop(dialogContext);
                await voiceService.speak('Note saved.');
              } else {
                await voiceService
                    .speak('Note is empty. Please type something first.');
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }
}
