import 'package:flutter/material.dart';

class JournalInputCard extends StatelessWidget {
  final TextEditingController controller;

  const JournalInputCard({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textColor = colors.onSurface;
    final mutedColor = colors.onSurfaceVariant;
    final borderColor = colors.outlineVariant;
    final accentColor = colors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.edit_note_rounded, color: accentColor, size: 25),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Let your thoughts flow',
                style: TextStyle(
                  color: textColor,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 6),

        Text(
          'No perfect words needed. Just be yourself.',
          style: theme.textTheme.bodyMedium?.copyWith(color: mutedColor),
        ),

        const SizedBox(height: 16),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              TextField(
                controller: controller,
                minLines: 5,
                maxLines: 12,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                cursorColor: accentColor,
                style: TextStyle(color: textColor, fontSize: 15, height: 1.7),
                decoration: InputDecoration(
                  hintText: "What's on your mind today?",
                  hintStyle: TextStyle(color: mutedColor, fontSize: 14),
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),

              const SizedBox(height: 12),

              Divider(color: borderColor),

              const SizedBox(height: 6),

              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, child) {
                  final text = value.text.trim();

                  final wordCount = text.isEmpty
                      ? 0
                      : text.split(RegExp(r'\s+')).length;

                  final writePace = Row(
                    children: [
                      Icon(Icons.spa_outlined, color: accentColor, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Write at your own pace',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: mutedColor,
                          ),
                        ),
                      ),
                    ],
                  );
                  final count = Text(
                    '$wordCount ${wordCount == 1 ? 'word' : 'words'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: mutedColor,
                      fontWeight: FontWeight.w500,
                    ),
                  );

                  if (MediaQuery.textScalerOf(context).scale(1) > 1.2) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [writePace, count],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: writePace),
                      const SizedBox(width: 8),
                      count,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
