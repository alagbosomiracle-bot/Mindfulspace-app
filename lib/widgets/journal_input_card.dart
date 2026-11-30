
import 'package:flutter/material.dart';

class JournalInputCard extends StatelessWidget {
  final TextEditingController controller;

  const JournalInputCard({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final surfaceColor = isDark
        ? const Color(0xFF2C2932)
        : const Color(0xFFFFFEFC);

    final textColor = isDark
        ? const Color(0xFFF4F0F7)
        : const Color(0xFF37323F);

    final mutedColor = isDark
        ? const Color(0xFFC0B9CA)
        : const Color(0xFF756F7B);

    final borderColor = isDark
        ? const Color(0xFF494351)
        : const Color(0xFFE6E0E9);

    final accentColor = isDark
        ? const Color(0xFFB9A8DD)
        : const Color(0xFF75639D);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.edit_note_rounded,
              color: accentColor,
              size: 25,
            ),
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
          style: TextStyle(
            color: mutedColor,
            fontSize: 13,
            height: 1.5,
          ),
        ),

        const SizedBox(height: 16),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: surfaceColor,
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
                textCapitalization:
                    TextCapitalization.sentences,
                cursorColor: accentColor,
                style: TextStyle(
                  color: textColor,
                  fontSize: 15,
                  height: 1.7,
                ),
                decoration: InputDecoration(
                  hintText: "What's on your mind today?",
                  hintStyle: TextStyle(
                    color: mutedColor,
                    fontSize: 14,
                  ),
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

                  return Row(
                    children: [
                      Icon(
                        Icons.spa_outlined,
                        color: accentColor,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Write at your own pace',
                          style: TextStyle(
                            color: mutedColor,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Text(
                        '$wordCount '
                        '${wordCount == 1 ? 'word' : 'words'}',
                        style: TextStyle(
                          color: mutedColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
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
