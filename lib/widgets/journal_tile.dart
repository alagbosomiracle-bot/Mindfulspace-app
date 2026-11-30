
import 'package:flutter/material.dart';

class JournalTile extends StatelessWidget {
  final Map<String, dynamic> entry;
  final VoidCallback onDelete;

  const JournalTile({
    super.key,
    required this.entry,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    const lavender = Color(0xFF8B7BB5);

    final surfaceColor = isDark
        ? const Color(0xFF2C2932)
        : const Color(0xFFFFFEFC);

    final textColor = isDark
        ? const Color(0xFFF4F0F7)
        : const Color(0xFF37323F);

    final mutedColor = isDark
        ? const Color(0xFFC0B9CA)
        : const Color(0xFF827D87);

    final borderColor = isDark
        ? const Color(0xFF494351)
        : lavender.withValues(alpha: 0.12);

    final mood = (entry['mood'] ?? 'Happy').toString();
    final content = (entry['content'] ?? '').toString().trim();

    final rawDate = entry['created_at']?.toString() ?? '';
    final parsedDate = DateTime.tryParse(rawDate)?.toLocal();

    final dateText = parsedDate == null
        ? 'Date unavailable'
        : '${_monthName(parsedDate.month)} '
          '${parsedDate.day}, ${parsedDate.year}';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: lavender.withValues(
                alpha: isDark ? 0.18 : 0.09,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              mood,
              style: TextStyle(
                color: isDark
                    ? const Color(0xFFD5C7F1)
                    : const Color(0xFF67548F),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          if (content.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              content,
              style: TextStyle(
                color: textColor,
                fontSize: 15,
                height: 1.55,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],

          const SizedBox(height: 14),

          Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: mutedColor,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  dateText,
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              IconButton(
                onPressed: onDelete,
                tooltip: 'Delete journal entry',
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: mutedColor,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _monthName(int month) {
    const months = [
      'January', 'February', 'March',
      'April', 'May', 'June',
      'July', 'August', 'September',
      'October', 'November', 'December',
    ];

    return months[month - 1];
  }
}
