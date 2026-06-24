import 'dart:async';
import 'package:flutter/material.dart';
import '../models/chapter.dart';
import '../services/voice_assistant_mixin.dart';
import '../services/voice_command_parser.dart';
import '../services/voice_manager.dart';
import '../widgets/global_fabs.dart';
import 'notes_page.dart';

class SlideViewPage extends StatefulWidget {
  final Chapter chapter;
  final Color courseColor;

  const SlideViewPage({
    super.key,
    required this.chapter,
    required this.courseColor,
  });

  @override
  State<SlideViewPage> createState() => _SlideViewPageState();
}

class _SlideViewPageState extends State<SlideViewPage>
    with SingleTickerProviderStateMixin, RouteAware, VoiceAssistantMixin {
  late TabController _tabController;
  List<String> _sentences = [];
  int _currentIndex = 0;
  bool _isPlaying = false;
  bool _isPaused = false;
  int _playSession = 0;

  @override
  void initState() {
    _tabController = TabController(length: 2, vsync: this);
    _sentences = widget.chapter.content
        .trim()
        .split(RegExp(r'(?<=[.!?])\s+'))
        .where((s) => s.trim().isNotEmpty)
        .toList();
    super.initState();
  }

  bool get _playbackActive => _isPlaying || _isPaused;

  void _cancelPlayback() {
    _playSession++;
    _isPlaying = false;
    VoiceManager.instance.setCommandInterceptor(null);
    unawaited(voiceService.stopAll());
  }

  bool _isPlaybackCommand(String command) {
    final c = command.toLowerCase();
    return c.contains('pause') ||
        c.contains('stop') ||
        c.contains('play') ||
        c.contains('start') ||
        c.contains('resume') ||
        c.contains('continue') ||
        c.contains('next') ||
        c.contains('previous') ||
        c.contains('prev') ||
        VoiceCommandParser.isBackCommand(command);
  }

  Future<bool> _handlePlaybackCommand(String command) async {
    if (!_isPlaybackCommand(command)) return false;

    final c = command.toLowerCase();

    if (VoiceCommandParser.isBackCommand(command)) {
      _cancelPlayback();
      if (!mounted) return true;
      await voiceService.stopAll();
      await voiceService.speak('Going back.');
      if (mounted) Navigator.pop(context);
      return true;
    }

    if (c.contains('pause')) {
      await _pause();
      await voiceService.speak('Paused.');
      return true;
    }
    if (c.contains('stop')) {
      await _stop();
      await voiceService.speak('Stopped.');
      return true;
    }
    if (c.contains('play') ||
        c.contains('start') ||
        c.contains('resume') ||
        c.contains('continue')) {
      if (!_isPlaying) unawaited(_play());
      return true;
    }
    if (c.contains('next')) {
      await _nextSentence();
      await voiceService.speak('Next sentence.');
      return true;
    }
    if (c.contains('previous') || c.contains('prev')) {
      await _prevSentence();
      await voiceService.speak('Previous sentence.');
      return true;
    }
    return false;
  }

  // ── Playback ──────────────────────────────────────────────────────────────

  Future<void> _play() async {
    if (_sentences.isEmpty) {
      await voiceService.speak('No content available.');
      return;
    }

    final session = ++_playSession;
    VoiceManager.instance.setCommandInterceptor(_handlePlaybackCommand);

    if (mounted) {
      setState(() {
        _isPlaying = true;
        _isPaused = false;
      });
    }

    try {
      if (_currentIndex == 0) {
        await voiceService.speak(widget.chapter.title);
        if (!mounted || session != _playSession || _isPaused) return;
      }

      for (int i = _currentIndex; i < _sentences.length; i++) {
        if (!mounted || session != _playSession || _isPaused) {
          if (mounted) {
            setState(() {
              _currentIndex = i;
              _isPlaying = false;
            });
          }
          return;
        }

        if (mounted) setState(() => _currentIndex = i);
        await voiceService.speak(_sentences[i].trim());
        if (!mounted || session != _playSession || _isPaused) {
          if (mounted) {
            setState(() {
              _currentIndex = i + 1 < _sentences.length ? i : i;
              _isPlaying = false;
            });
          }
          return;
        }

        // Brief window between sentences so voice commands can be heard.
        final cmd = await voiceService.listenOnce(
          timeout: const Duration(seconds: 2),
        );
        if (!mounted || session != _playSession) return;
        if (cmd != null && await _handlePlaybackCommand(cmd)) {
          if (_isPaused || !_isPlaying || session != _playSession) return;
        }
      }

      if (mounted && session == _playSession) {
        setState(() {
          _isPlaying = false;
          _isPaused = false;
          _currentIndex = 0;
        });
      }
    } finally {
      if (session == _playSession) {
        VoiceManager.instance.setCommandInterceptor(null);
      }
    }
  }

  Future<void> _pause() async {
    if (mounted) setState(() => _isPaused = true);
    await voiceService.stopSpeaking();
  }

  Future<void> _stop() async {
    _cancelPlayback();
    if (mounted) {
      setState(() {
        _isPlaying = false;
        _isPaused = false;
        _currentIndex = 0;
      });
    }
  }

  Future<void> _prevSentence() async {
    await voiceService.stopSpeaking();
    if (_currentIndex > 0 && mounted) {
      setState(() {
        _isPaused = true;
        _isPlaying = false;
        _currentIndex--;
      });
    }
  }

  Future<void> _nextSentence() async {
    await voiceService.stopSpeaking();
    if (_currentIndex < _sentences.length - 1 && mounted) {
      setState(() {
        _isPaused = true;
        _isPlaying = false;
        _currentIndex++;
      });
    }
  }

  // ── Voice ─────────────────────────────────────────────────────────────────

  @override
  bool shouldHandleCommandWhileSpeaking(String command) {
    return _playbackActive && _isPlaybackCommand(command);
  }

  @override
  Future<void> onBeforeVoiceBack() async {
    _cancelPlayback();
  }

  @override
  void didPop() {
    _cancelPlayback();
    super.didPop();
  }

  @override
  Future<void> readPageContent() async {
    await voiceService
        .speak('Chapter ${widget.chapter.number}. ${widget.chapter.title}.');
    await voiceService.speak('Say play to start reading. '
        'Say pause to pause. '
        'Say resume to continue. '
        'Say stop to stop. '
        'Say next for next sentence. '
        'Say previous for previous sentence. '
        'Say notes to open notes. '
        'Say back to go back.');
  }

  @override
  Future<void> handlePageSpecificCommand(String command) async {
    if (_playbackActive && await _handlePlaybackCommand(command)) return;

    final c = command.toLowerCase();

    if (c.contains('play') ||
        c.contains('start') ||
        c.contains('resume') ||
        c.contains('continue')) {
      if (!_isPlaying) unawaited(_play());
      return;
    }
    if (c.contains('pause')) {
      await _pause();
      await voiceService.speak('Paused.');
      return;
    }
    if (c.contains('stop')) {
      await _stop();
      await voiceService.speak('Stopped.');
      return;
    }
    if (c.contains('next')) {
      await _nextSentence();
      await voiceService.speak('Next sentence.');
      return;
    }
    if (c.contains('previous') || c.contains('prev')) {
      await _prevSentence();
      await voiceService.speak('Previous sentence.');
      return;
    }
    if (c.contains('note')) {
      await readNavigation('Notes');
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                NotesPage(courseName: 'Chapter ${widget.chapter.number}'),
          ),
        );
      }
      return;
    }
    if (c.contains('read') || c.contains('help') || c.contains('repeat')) {
      await readPageContent();
      return;
    }
  }

  @override
  void dispose() {
    _cancelPlayback();
    _tabController.dispose();
    super.dispose();
  }

  // ── UI ────────────────────────────────────────────────────────────────────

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
              )),
          IconButton(
              icon: const Icon(Icons.volume_up),
              tooltip: 'Read page',
              onPressed: readPageContent),
          IconButton(
              icon: const Icon(Icons.note),
              tooltip: 'Notes',
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NotesPage(
                        courseName: 'Chapter ${widget.chapter.number}'),
                  ))),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.article), text: 'Content'),
            Tab(icon: Icon(Icons.headphones), text: 'Audio'),
          ],
        ),
      ),
      body: Column(children: [
        Expanded(
            child: TabBarView(
          controller: _tabController,
          children: [_buildContentView(), _buildAudioView()],
        )),
        _buildControls(),
      ]),
      floatingActionButton:
          GlobalFABs(notesContextTitle: 'Chapter ${widget.chapter.number}'),
    );
  }

  Widget _buildContentView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.chapter.title,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const Divider(height: 32),
        if (_sentences.isEmpty)
          Text(widget.chapter.content,
              style: const TextStyle(fontSize: 16, height: 1.7))
        else
          RichText(
              text: TextSpan(
            style:
                const TextStyle(fontSize: 16, height: 1.7, color: Colors.black),
            children: List.generate(_sentences.length, (i) {
              final current = i == _currentIndex && (_isPlaying || _isPaused);
              return TextSpan(
                text: '${_sentences[i]} ',
                style: TextStyle(
                  backgroundColor: current
                      ? widget.courseColor.withValues(alpha: 0.25)
                      : Colors.transparent,
                  fontWeight: current ? FontWeight.bold : FontWeight.normal,
                ),
              );
            }),
          )),
      ]),
    );
  }

  Widget _buildAudioView() {
    final progress =
        _sentences.isEmpty ? 0.0 : (_currentIndex + 1) / _sentences.length;
    return Center(
        child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.headphones, size: 80, color: widget.courseColor),
        const SizedBox(height: 24),
        Text(widget.chapter.title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center),
        const SizedBox(height: 24),
        LinearProgressIndicator(
          value: progress,
          backgroundColor: Colors.grey[300],
          valueColor: AlwaysStoppedAnimation<Color>(widget.courseColor),
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
        const SizedBox(height: 8),
        Text(
            _sentences.isEmpty
                ? ''
                : 'Sentence ${_currentIndex + 1} of ${_sentences.length}',
            style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 32),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
              icon: const Icon(Icons.skip_previous),
              iconSize: 40,
              color: Colors.grey[700],
              onPressed: _prevSentence),
          const SizedBox(width: 16),
          GestureDetector(
            onTap: _isPlaying ? _pause : _play,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                  color: widget.courseColor, shape: BoxShape.circle),
              child: Icon(_isPlaying ? Icons.pause : Icons.play_arrow,
                  color: Colors.white, size: 40),
            ),
          ),
          const SizedBox(width: 16),
          IconButton(
              icon: const Icon(Icons.skip_next),
              iconSize: 40,
              color: Colors.grey[700],
              onPressed: _nextSentence),
        ]),
        const SizedBox(height: 16),
        TextButton.icon(
            onPressed: _stop,
            icon: const Icon(Icons.stop),
            label: const Text('Stop & Reset'),
            style: TextButton.styleFrom(foregroundColor: Colors.grey[600])),
        const SizedBox(height: 16),
        Text(
          _isPlaying
              ? 'Reading...'
              : _isPaused
                  ? 'Paused — say resume'
                  : _currentIndex > 0
                      ? 'Stopped at sentence ${_currentIndex + 1}'
                      : 'Say play to start',
          style: TextStyle(fontSize: 13, color: Colors.grey[600]),
        ),
      ]),
    ));
  }

  Widget _buildControls() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.grey.withValues(alpha: 0.3), blurRadius: 5)
        ],
      ),
      child: Row(children: [
        IconButton(
            icon: const Icon(Icons.skip_previous),
            onPressed: _prevSentence,
            color: widget.courseColor),
        Expanded(
            child: ElevatedButton.icon(
          onPressed: _isPlaying ? _pause : _play,
          icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
          label: Text(_isPlaying
              ? 'Pause'
              : _isPaused
                  ? 'Resume'
                  : 'Read Aloud'),
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.courseColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        )),
        IconButton(
            icon: const Icon(Icons.skip_next),
            onPressed: _nextSentence,
            color: widget.courseColor),
        IconButton(
            icon: const Icon(Icons.stop),
            onPressed: _stop,
            color: Colors.grey[600]),
      ]),
    );
  }
}
