import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/chat_provider.dart';
import '../theme/app_theme.dart';

class ModelPicker extends StatelessWidget {
  const ModelPicker({super.key});

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PopupMenuButton<ModelChoice>(
      initialValue: chat.model,
      onSelected: (v) => chat.model = v,
      color: isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : AppTheme.surfaceLight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark ? Colors.white12 : Colors.black12,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.bolt, size: 14, color: AppTheme.accent),
            const SizedBox(width: 4),
            Text(
              chat.model.label,
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF15192B),
                fontSize: 12,
              ),
            ),
            Icon(
              Icons.arrow_drop_down,
              size: 16,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
          ],
        ),
      ),
      itemBuilder: (_) => ModelChoice.values
          .map(
            (m) => PopupMenuItem(
              value: m,
              child: Text(
                m.label,
                style: TextStyle(
                  color: isDark ? Colors.white : const Color(0xFF15192B),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}
