import 'package:flutter/material.dart';

import '../services/journal_service.dart';
import '../widgets/journal_header.dart';
import '../widgets/journal_input_card.dart';
import '../widgets/mood_selector.dart';
import '../widgets/primary_button.dart';
import '../widgets/journal_tile.dart';

class JournalScreen extends StatefulWidget {
  final JournalService? journalService;

  final String? userId;

  const JournalScreen({super.key, this.journalService, this.userId});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  late final JournalService _journalService;
  JournalSubmission? _pendingSubmission;

  final TextEditingController _controller = TextEditingController();

  List<Map<String, dynamic>> entries = [];

  bool isLoading = false;
  bool isSaving = false;
  bool isDeleting = false;
  bool hasLoadedEntries = false;
  bool hasDraft = false;
  bool allowPop = false;
  bool isConfirmingLeave = false;
  String? loadError;

  String selectedMood = '😊 Happy';

  @override
  void initState() {
    super.initState();
    _journalService =
        widget.journalService ?? JournalService(userId: widget.userId);
    _controller.addListener(_handleDraftChanged);
    loadEntries();
  }

  void _handleDraftChanged() {
    final containsDraft = _controller.text.trim().isNotEmpty;

    if (containsDraft == hasDraft || !mounted) return;

    setState(() {
      hasDraft = containsDraft;
    });
  }

  // LOAD REFLECTIONS

  Future<bool> loadEntries() async {
    if (!mounted || isLoading || isDeleting) return false;

    setState(() {
      isLoading = true;
    });

    try {
      final data = await _journalService.getEntries();

      if (!mounted) return false;

      setState(() {
        entries = data;
        hasLoadedEntries = true;
        loadError = null;
      });
      return true;
    } catch (error) {
      debugPrint('Journal loading failed (${error.runtimeType}).');

      if (!mounted) return false;

      setState(() {
        loadError = "We couldn't load your reflections. Please try again.";
      });
      return false;
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // SAVE REFLECTION

  Future<void> saveEntry() async {
    final originalText = _controller.text;
    final text = originalText.trim();

    if (text.isEmpty || isSaving || isDeleting || isLoading) {
      return;
    }

    final pending = _pendingSubmission;
    final submission = pending?.content == text && pending?.mood == selectedMood
        ? pending!
        : JournalSubmission(text, selectedMood);
    _pendingSubmission = submission;
    setState(() {
      isSaving = true;
    });

    try {
      await _journalService.addEntry(submission);
      _pendingSubmission = null;

      if (!mounted) return;

      if (_controller.text == originalText && selectedMood == submission.mood) {
        _controller.clear();
      }

      final refreshed = await loadEntries();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            refreshed
                ? '🌿 Your thoughts have been safely planted.'
                : 'Your reflection was saved, but your journal '
                      "couldn't refresh. Tap Retry to try again.",
          ),
        ),
      );
    } catch (error) {
      debugPrint('Journal saving failed (${error.runtimeType}).');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Journal save could not be confirmed. Retry the same draft to avoid a duplicate.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  Future<void> _confirmLeaving() async {
    if (isConfirmingLeave) return;

    isConfirmingLeave = true;
    final saving = isSaving;

    try {
      final shouldDiscard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final theme = Theme.of(dialogContext);
          final colors = theme.colorScheme;

          return AlertDialog(
            backgroundColor: colors.surface,
            icon: Icon(
              saving ? Icons.hourglass_top_rounded : Icons.edit_note_rounded,
              color: colors.primary,
            ),
            title: Text(
              saving ? 'Saving your reflection' : 'Leave without saving?',
              textAlign: TextAlign.center,
            ),
            content: Text(
              saving
                  ? 'Your reflection is still saving. Please wait before '
                        'leaving this page.'
                  : 'Your reflection has not been saved. Leave and discard '
                        'this draft?',
              textAlign: TextAlign.center,
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop(false);
                },
                child: const Text('Keep writing'),
              ),
              if (!saving)
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop(true);
                  },
                  style: TextButton.styleFrom(foregroundColor: colors.error),
                  child: const Text('Discard draft'),
                ),
            ],
          );
        },
      );

      if (!mounted || shouldDiscard != true) return;

      _controller.clear();
      setState(() {
        allowPop = true;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pop();
        }
      });
    } finally {
      isConfirmingLeave = false;
    }
  }

  // DELETE REFLECTION WITH CONFIRMATION

  Future<void> deleteEntry(int id) async {
    if (isDeleting || isSaving || isLoading) return;

    setState(() {
      isDeleting = true;
    });

    try {
      final isDark = Theme.of(context).brightness == Brightness.dark;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            scrollable: true,

            backgroundColor: isDark
                ? const Color(0xFF2C2932)
                : const Color(0xFFFFFEFC),

            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),

            icon: Icon(
              Icons.delete_outline_rounded,
              size: 36,
              color: isDark ? const Color(0xFFE3A09C) : const Color(0xFF994C4A),
            ),

            title: Text(
              'Delete reflection?',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark
                    ? const Color(0xFFF4F0F7)
                    : const Color(0xFF37323F),
                fontWeight: FontWeight.w700,
                fontSize: 22,
              ),
            ),

            content: Text(
              'This reflection will be removed from '
              'your journal. This action cannot be undone.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark
                    ? const Color(0xFFC0B9CA)
                    : const Color(0xFF756F7B),
                height: 1.6,
                fontSize: 14,
              ),
            ),

            actions: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      autofocus: true,
                      onPressed: () {
                        Navigator.of(dialogContext).pop(false);
                      },
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: isDark
                            ? const Color(0xFF40364F)
                            : const Color(0xFFF0EBF5),
                        foregroundColor: isDark
                            ? const Color(0xFFB9A8DD)
                            : const Color(0xFF75639D),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Keep reflection',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(dialogContext).pop(true);
                      },
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: const Color(0xFF994C4A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Delete reflection',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) return;

      await _journalService.deleteEntry(id);

      if (!mounted) return;

      setState(() {
        entries.removeWhere((entry) => entry['id'] == id);
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Reflection deleted.')));
    } catch (error) {
      debugPrint('Journal deletion failed (${error.runtimeType}).');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to delete this reflection. '
            'Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isDeleting = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleDraftChanged);
    _controller.dispose();
    super.dispose();
  }

  // JOURNAL INTERFACE

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final textColor = isDark
        ? const Color(0xFFF4F0F7)
        : const Color(0xFF37323F);

    return PopScope<void>(
      canPop: (!hasDraft && !isSaving) || allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && (hasDraft || isSaving)) {
          _confirmLeaving();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Journal')),

        body: SafeArea(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,

            padding: const EdgeInsets.all(20),

            children: [
              const JournalHeader(),

              const SizedBox(height: 24),

              MoodSelector(
                selectedMood: selectedMood,
                onChanged: (mood) {
                  setState(() {
                    selectedMood = mood;
                  });
                },
              ),

              const SizedBox(height: 20),

              JournalInputCard(controller: _controller),

              const SizedBox(height: 16),

              PrimaryButton(
                premium: true,
                text: isSaving ? 'Saving...' : 'Save Reflection',

                icon: isSaving ? Icons.hourglass_top : Icons.book_outlined,

                onPressed: isSaving || isDeleting || isLoading
                    ? null
                    : () => saveEntry(),
              ),

              const SizedBox(height: 32),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your reflections',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),

                  if (!isLoading)
                    Text(
                      '${entries.length} '
                      '${entries.length == 1 ? 'entry' : 'entries'}',
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xFFC0B9CA)
                            : const Color(0xFF827D87),
                        fontSize: 12,
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 16),

              if (isLoading && hasLoadedEntries)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(),
                ),

              if (isLoading && !hasLoadedEntries)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (loadError != null && entries.isEmpty)
                _buildLoadError(context)
              else if (entries.isEmpty && hasLoadedEntries)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      'Your reflections will appear here.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else ...[
                if (loadError != null) _buildLoadError(context),
                ...entries.map(
                  (entry) => JournalTile(
                    entry: entry,
                    onDelete: () => deleteEntry(entry['id']),
                  ),
                ),
              ],

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadError(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final busy = isLoading || isSaving || isDeleting;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Icon(Icons.cloud_off_outlined, color: colors.error, size: 28),
            const SizedBox(height: 10),
            Text(
              "We couldn't load your reflections",
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              entries.isEmpty
                  ? 'Please check your connection and try again.'
                  : 'Your previously loaded reflections are still shown.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: busy ? null : () => loadEntries(),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
