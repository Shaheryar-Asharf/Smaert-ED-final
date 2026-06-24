import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../providers/voice_provider.dart';
import '../theme/app_theme.dart';

class VoiceOrb extends StatefulWidget {
  const VoiceOrb({
    super.key,
    required this.state,
    required this.onTap,
    this.size = 140,
  });

  final VoiceState state;
  final VoidCallback onTap;
  final double size;

  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb> with TickerProviderStateMixin {
  late final AnimationController _pulse;
  late final AnimationController _spin;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _pulse.dispose();
    _spin.dispose();
    super.dispose();
  }

  Color _coreColor() {
    switch (widget.state) {
      case VoiceState.idle:
        return AppTheme.subtle;
      case VoiceState.wakeListening:
        return AppTheme.accent;
      case VoiceState.listening:
        return Colors.redAccent;
      case VoiceState.transcribing:
        return Colors.lightBlueAccent;
      case VoiceState.thinking:
        return Colors.amber;
      case VoiceState.speaking:
        return AppTheme.primary;
    }
  }

  String _label() {
    switch (widget.state) {
      case VoiceState.idle:
        return 'Tap or say "Hi Smarted"';
      case VoiceState.wakeListening:
        return 'Listening for "Hi Smarted"…';
      case VoiceState.listening:
        return 'I\'m listening…';
      case VoiceState.transcribing:
        return 'Understanding…';
      case VoiceState.thinking:
        return 'Thinking…';
      case VoiceState.speaking:
        return 'Speaking — tap to interrupt';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final core = _coreColor();
    final innerBg = isDark ? AppTheme.bgDark : AppTheme.bgLight;
    final labelColor = isDark ? Colors.white70 : const Color(0xFF55607A);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: Listenable.merge([_pulse, _spin]),
            builder: (context, _) {
              final scale = 0.9 + (_pulse.value * 0.18);
              return SizedBox(
                width: widget.size * 1.5,
                height: widget.size * 1.5,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.scale(
                      scale: scale,
                      child: Container(
                        width: widget.size,
                        height: widget.size,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              core.withValues(alpha: 0.6),
                              core.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Transform.rotate(
                      angle: _spin.value * 2 * math.pi,
                      child: Container(
                        width: widget.size * 0.85,
                        height: widget.size * 0.85,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: SweepGradient(
                            colors: [
                              core,
                              AppTheme.accent,
                              AppTheme.primary,
                              core,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: core.withValues(alpha: 0.5),
                              blurRadius: 30,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      width: widget.size * 0.7,
                      height: widget.size * 0.7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: innerBg,
                      ),
                      child: Icon(
                        widget.state == VoiceState.speaking
                            ? Icons.graphic_eq
                            : (widget.state == VoiceState.listening
                                ? Icons.mic
                                : Icons.auto_awesome),
                        color: isDark ? Colors.white : const Color(0xFF15192B),
                        size: widget.size * 0.32,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _label(),
          style: TextStyle(
            color: labelColor,
            fontSize: 13,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}
