
import 'package:flutter/material.dart';

class MoodSelector extends StatelessWidget {
  final String selectedMood;
  final ValueChanged<String> onChanged;

  const MoodSelector({
    super.key,
    required this.selectedMood,
    required this.onChanged,
  });

  static const moods = [
    '😊 Happy',
    '😌 Calm',
    '😔 Sad',
    '😡 Angry',
    '😴 Tired',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    const lavender = Color(0xFF8B7BB5);

    final textColor = isDark
        ? const Color(0xFFF4F0F7)
        : const Color(0xFF37323F);

    final mutedColor = isDark
        ? const Color(0xFFC0B9CA)
        : const Color(0xFF827D87);

    final accentColor = isDark
        ? const Color(0xFFB9A8DD)
        : const Color(0xFF75639D);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'How are you feeling today?',
          style: TextStyle(
            color: textColor,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),

        const SizedBox(height: 6),

        Text(
          "Whatever you're feeling, there's room for it here.",
          style: TextStyle(
            color: mutedColor,
            fontSize: 13,
            height: 1.5,
          ),
        ),

        const SizedBox(height: 16),

        LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 8.0;

            final textScale =
                MediaQuery.textScalerOf(context).scale(12) / 12;

            final columns =
                constraints.maxWidth >= 300 && textScale <= 1.2
                    ? 5
                    : 3;

            final itemWidth =
                (constraints.maxWidth -
                    (spacing * (columns - 1))) /
                columns;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              alignment: WrapAlignment.center,
              children: moods.map((mood) {
                final selected = mood == selectedMood;

                final emoji = mood.split(' ').first;
                final label = mood.split(' ').last;

                final background = selected
                    ? (isDark
                        ? const Color(0xFF49405E)
                        : const Color(0xFFEAE3F4))
                    : (isDark
                        ? const Color(0xFF2C2932)
                        : const Color(0xFFFFFEFC));

                final borderColor = selected
                    ? lavender
                    : (isDark
                        ? const Color(0xFF494351)
                        : const Color(0xFFE6E0E9));

                return SizedBox(
                  width: itemWidth,
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: label,
                    child: Material(
                      color: background,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onChanged(mood),
                        child: AnimatedContainer(
                          duration:
                              const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(16),
                            border: Border.all(
                              color: borderColor,
                              width: selected ? 1.5 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                emoji,
                                style: const TextStyle(
                                  fontSize: 25,
                                ),
                              ),

                              const SizedBox(height: 8),

                              Text(
                                label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),

                              const SizedBox(height: 8),

                              Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                size: 14,
                                color: selected
                                    ? accentColor
                                    : borderColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
