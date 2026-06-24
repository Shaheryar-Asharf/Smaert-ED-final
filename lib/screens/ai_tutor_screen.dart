import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/chat_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/voice_provider.dart';
import '../services/wake_word_service.dart';
import '../theme/app_theme.dart';
import '../utils/language_detector.dart';
import '../widgets/message_bubble.dart';
import '../widgets/model_picker.dart';
import '../widgets/voice_orb.dart';
import 'upload_screen.dart';

class AiTutorScreen extends StatefulWidget {
  const AiTutorScreen({super.key});

  @override
  State<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends State<AiTutorScreen>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  StreamSubscription<WakeEvent>? _wakeSub;
  bool _booted = false;
  VoiceProvider? _voice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    if (_booted) return;
    _booted = true;
    final voice = context.read<VoiceProvider>();
    _voice = voice;
    final chat = context.read<ChatProvider>();
    chat.seedGreeting();
    unawaited(chat.loadHistory().then((_) => _scrollToBottom()));
    await voice.init();
    voice.autoBargeIn = false;

    await voice.speakAnswer(
      'SmartED tutor is ready. Say hi smart e d to start, then just keep talking. '
      'After each answer I keep listening, so you never need to tap the '
      'screen. Say stop when you are finished. Say upload PDF to add notes. '
      'You can also say dark mode or light mode at any time. Long press to '
      'repeat my last answer.',
      locale: 'en-US',
    );

    _wakeSub = voice.wake.onWakeIntent.listen((event) async {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      if (event.intent == WakeIntent.upload) {
        await _onUpload();
      } else {
        await _runTurn(triggeredByWake: true);
      }
    });
    voice.onUserInterrupt = () async {
      if (mounted) await _runTurn();
    };
    await voice.startWakeWord();
  }

  Future<void> _teardown() async {
    await _wakeSub?.cancel();
    _wakeSub = null;
    await _voice?.shutdown();
  }

  @override
  void dispose() {
    unawaited(_teardown());
    _scroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static final RegExp _spokenUploadIntent = RegExp(
    r'\b(upload|add|attach)\b.*\b(pdf|p\s*d\s*f|notes|document|file)\b',
    caseSensitive: false,
  );

  Future<void> _runTurn({bool triggeredByWake = false}) async {
    final voice = context.read<VoiceProvider>();
    final chat = context.read<ChatProvider>();
    final theme = context.read<ThemeProvider>();

    bool deferredUpload = false;

    await voice.runTurn(
      triggeredByWake: triggeredByWake,
      ask: (userText) async {
        final themeReply = theme.tryHandleVoiceCommand(userText);
        if (themeReply != null) return themeReply;

        if (_spokenUploadIntent.hasMatch(userText)) {
          deferredUpload = true;
          voice.endConversation();
          return 'Opening the upload by voice now.';
        }

        final reply = await chat.askOnce(userText);
        _scrollToBottom();
        return reply.text;
      },
      localeFor: (reply) =>
          LanguageDetector.localeFor(LanguageDetector.detect(reply)),
    );

    if (deferredUpload && mounted) {
      await _onUpload();
    }
  }

  Future<void> _onTap() async {
    final voice = context.read<VoiceProvider>();
    if (voice.state == VoiceState.speaking) {
      await voice.stopSpeaking();
      return;
    }
    if (voice.state == VoiceState.listening ||
        voice.state == VoiceState.transcribing) {
      await voice.abortListening();
      return;
    }
    await _runTurn();
  }

  Future<void> _onLongPress() async {
    final voice = context.read<VoiceProvider>();
    HapticFeedback.heavyImpact();
    final lang = LanguageDetector.detect(voice.lastAssistant);
    await voice.repeatLast(locale: LanguageDetector.localeFor(lang));
  }

  Future<void> _onUpload() async {
    HapticFeedback.selectionClick();
    final voice = context.read<VoiceProvider>();
    final api = context.read<ChatProvider>().api;
    await voice.runVoiceUpload(
      uploadFile: (file) async {
        final name = file.path.split(Platform.pathSeparator).last;
        return api.uploadPdf(file.path, name);
      },
    );
  }

  void _openManualUpload() {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UploadScreen()),
    );
  }

  Future<void> _toggleWake() async {
    final voice = context.read<VoiceProvider>();
    voice.wakeEnabled = !voice.wakeEnabled;
    if (voice.wakeEnabled) {
      await voice.startWakeWord();
      await voice.speakAnswer('Wake word on.', locale: 'en-US');
    } else {
      await voice.stopWakeWord();
      await voice.speakAnswer('Wake word off. Tap to talk.', locale: 'en-US');
    }
  }

  Future<void> _toggleTheme() async {
    final theme = context.read<ThemeProvider>();
    final voice = context.read<VoiceProvider>();
    final next = theme.mode == AppThemeMode.dark
        ? AppThemeMode.light
        : AppThemeMode.dark;
    await theme.setMode(next);
    HapticFeedback.selectionClick();
    await voice.speakAnswer('${next.spokenLabel} theme on.', locale: 'en-US');
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 80), () {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _stateLabel(VoiceState s) {
    switch (s) {
      case VoiceState.idle:
        return 'Ready. Tap anywhere to ask a question.';
      case VoiceState.wakeListening:
        return 'Waiting for the words Hi Smarted.';
      case VoiceState.listening:
        return 'Listening to you now.';
      case VoiceState.transcribing:
        return 'Understanding what you said.';
      case VoiceState.thinking:
        return 'Thinking about your answer.';
      case VoiceState.speaking:
        return 'Speaking. Tap to interrupt.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final voice = context.watch<VoiceProvider>();
    final chat = context.watch<ChatProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgTop = isDark ? const Color(0xFF0F1430) : const Color(0xFFE8ECFB);
    final bgBottom = isDark ? AppTheme.bgDark : AppTheme.bgLight;
    final stateColor = isDark ? Colors.white : const Color(0xFF15192B);
    final partialColor = isDark ? Colors.white60 : const Color(0xFF55607A);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) await _teardown();
      },
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.bgDark : AppTheme.bgLight,
        body: SafeArea(
          child: Semantics(
            container: true,
            button: true,
            enabled: true,
            label: 'SmartED AI tutor. ${_stateLabel(voice.state)}',
            hint: 'Double tap to talk. Long press to repeat the last answer.',
            onTap: _onTap,
            onLongPress: _onLongPress,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _onTap,
              onLongPress: _onLongPress,
              onSecondaryTap: _onUpload,
              child: _AccessibleShortcuts(
                onUpload: _onUpload,
                onToggleWake: _toggleWake,
                onRepeat: _onLongPress,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [bgTop, bgBottom],
                    ),
                  ),
                  child: Column(
                    children: [
                      _TopBar(
                        onBack: () => Navigator.maybePop(context),
                        onUpload: _onUpload,
                        onUploadLongPress: _openManualUpload,
                        onToggleWake: _toggleWake,
                        wakeOn: voice.wakeEnabled,
                        onToggleTheme: _toggleTheme,
                        themeMode: context.watch<ThemeProvider>().mode,
                      ),
                      Expanded(
                        child: chat.messages.isEmpty
                            ? const SizedBox()
                            : ListView.builder(
                                controller: _scroll,
                                padding: const EdgeInsets.only(top: 8, bottom: 12),
                                itemCount: chat.messages.length,
                                itemBuilder: (_, i) =>
                                    MessageBubble(msg: chat.messages[i]),
                              ),
                      ),
                      if (voice.lastUserUtterance.isNotEmpty &&
                          voice.state == VoiceState.transcribing)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 6),
                          child: Text(
                            voice.lastUserUtterance,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: partialColor,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 8, 0, 12),
                        child: ExcludeSemantics(
                          child: VoiceOrb(
                            state: voice.state,
                            onTap: _onTap,
                            size: 160,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
                        child: Text(
                          _stateLabel(voice.state),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: stateColor,
                            fontSize: 16,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.onBack,
    required this.onUpload,
    required this.onUploadLongPress,
    required this.onToggleWake,
    required this.wakeOn,
    required this.onToggleTheme,
    required this.themeMode,
  });

  final VoidCallback onBack;
  final VoidCallback onUpload;
  final VoidCallback onUploadLongPress;
  final VoidCallback onToggleWake;
  final bool wakeOn;
  final VoidCallback onToggleTheme;
  final AppThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back to dashboard',
            onPressed: onBack,
          ),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppTheme.primary, AppTheme.accent],
              ),
            ),
            child: const Icon(Icons.school, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 10),
          const Text(
            'AI Tutor',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 20,
              letterSpacing: 0.5,
            ),
          ),
          const Spacer(),
          const ModelPicker(),
          const SizedBox(width: 4),
          IconButton(
            tooltip: themeMode == AppThemeMode.dark
                ? 'Theme: dark'
                : 'Theme: light',
            icon: Icon(themeMode == AppThemeMode.dark
                ? Icons.dark_mode_outlined
                : Icons.light_mode_outlined),
            onPressed: onToggleTheme,
          ),
          IconButton(
            tooltip: wakeOn ? 'Wake word on' : 'Wake word off',
            icon: Icon(wakeOn ? Icons.hearing : Icons.hearing_disabled),
            onPressed: onToggleWake,
          ),
          GestureDetector(
            onLongPress: onUploadLongPress,
            child: TextButton.icon(
              onPressed: onUpload,
              icon: const Icon(Icons.record_voice_over_outlined, size: 18),
              label: const Text(
                'Upload PDF',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccessibleShortcuts extends StatelessWidget {
  const _AccessibleShortcuts({
    required this.child,
    required this.onUpload,
    required this.onToggleWake,
    required this.onRepeat,
  });

  final Widget child;
  final VoidCallback onUpload;
  final VoidCallback onToggleWake;
  final VoidCallback onRepeat;

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.keyR): _RepeatIntent(),
        SingleActivator(LogicalKeyboardKey.keyU): _UploadIntent(),
        SingleActivator(LogicalKeyboardKey.keyW): _WakeIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _RepeatIntent: CallbackAction<_RepeatIntent>(
              onInvoke: (_) => onRepeat()),
          _UploadIntent: CallbackAction<_UploadIntent>(
              onInvoke: (_) => onUpload()),
          _WakeIntent: CallbackAction<_WakeIntent>(
              onInvoke: (_) => onToggleWake()),
        },
        child: Focus(autofocus: true, child: child),
      ),
    );
  }
}

class _RepeatIntent extends Intent {
  const _RepeatIntent();
}

class _UploadIntent extends Intent {
  const _UploadIntent();
}

class _WakeIntent extends Intent {
  const _WakeIntent();
}
