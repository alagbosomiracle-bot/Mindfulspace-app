import 'dart:async';

import 'package:flutter/material.dart';

import '../models/gratitude_entry.dart';
import '../services/gratitude_service.dart';
import '../theme/design_tokens.dart';
import '../widgets/primary_button.dart';

class GratitudeScreen extends StatefulWidget {
  const GratitudeScreen({
    super.key,
    required this.userId,
    this.gratitudeService,
  });

  final String userId;
  final GratitudeService? gratitudeService;

  @override
  State<GratitudeScreen> createState() => _GratitudeScreenState();
}

class _GratitudeScreenState extends State<GratitudeScreen> {
  late GratitudeService _service;
  late String _ownerUserId;
  final TextEditingController _textController = TextEditingController();
  StreamSubscription<String?>? _authSubscription;

  List<GratitudeEntry> _entries = [];
  _PendingSave? _pendingSave;
  String? _validationError;
  String? _saveError;
  String? _deletingEntryId;

  int _loadGeneration = 0;
  int _accountGeneration = 0;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasLoadError = false;
  bool _accountChanged = false;
  bool _isConfirmingLeave = false;
  bool _allowPop = false;
  bool _ignoreTextChanges = false;

  bool get _hasUnresolvedDraft =>
      _textController.text.trim().isNotEmpty || _pendingSave != null;

  bool get _isBusy => _isSaving || _deletingEntryId != null;

  @override
  void initState() {
    super.initState();
    _ownerUserId = widget.userId;
    _service =
        widget.gratitudeService ?? GratitudeService(userId: widget.userId);
    _textController.addListener(_handleTextChanged);
    _listenForAccountChanges();
    _loadEntries();
  }

  @override
  void didUpdateWidget(covariant GratitudeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId == widget.userId &&
        identical(oldWidget.gratitudeService, widget.gratitudeService)) {
      return;
    }

    _authSubscription?.cancel();
    _accountGeneration++;
    _loadGeneration++;
    _ownerUserId = widget.userId;
    _service =
        widget.gratitudeService ?? GratitudeService(userId: widget.userId);
    _clearText();
    setState(() {
      _entries = [];
      _pendingSave = null;
      _validationError = null;
      _saveError = null;
      _deletingEntryId = null;
      _isLoading = true;
      _isSaving = false;
      _hasLoadError = false;
      _accountChanged = false;
      _allowPop = false;
    });
    _listenForAccountChanges();
    _loadEntries();
  }

  void _listenForAccountChanges() {
    final service = _service;
    final ownerUserId = _ownerUserId;
    _authSubscription = service.authUserChanges.listen(
      (activeUserId) {
        if (!mounted ||
            !identical(service, _service) ||
            ownerUserId != _ownerUserId) {
          return;
        }
        if (activeUserId != ownerUserId) {
          _clearForAccountChange();
        }
      },
      onError: (Object _) {
        if (mounted &&
            identical(service, _service) &&
            ownerUserId == _ownerUserId) {
          _clearForAccountChange();
        }
      },
    );
  }

  void _clearForAccountChange() {
    if (!mounted || _accountChanged) return;

    _accountGeneration++;
    _loadGeneration++;
    _clearText();
    setState(() {
      _entries = [];
      _pendingSave = null;
      _validationError = null;
      _saveError = null;
      _deletingEntryId = null;
      _isLoading = false;
      _isSaving = false;
      _hasLoadError = false;
      _accountChanged = true;
    });
  }

  bool _hasCurrentAccount() =>
      !_accountChanged &&
      widget.userId == _ownerUserId &&
      _service.ownerUserId == _ownerUserId &&
      _service.activeUserId == _ownerUserId;

  void _handleTextChanged() {
    if (!mounted || _ignoreTextChanges) return;

    if (_validationError != null && _textController.text.trim().isNotEmpty) {
      setState(() {
        _validationError = null;
      });
      return;
    }

    setState(() {});
  }

  void _clearText() {
    _ignoreTextChanges = true;
    _textController.clear();
    _ignoreTextChanges = false;
  }

  Future<bool> _loadEntries() async {
    if (!_hasCurrentAccount()) {
      _clearForAccountChange();
      return false;
    }

    final generation = ++_loadGeneration;
    final accountGeneration = _accountGeneration;
    setState(() {
      _isLoading = true;
      _hasLoadError = false;
    });

    try {
      final entries = await _service.getEntries();
      if (!mounted ||
          generation != _loadGeneration ||
          accountGeneration != _accountGeneration) {
        return false;
      }
      if (!_hasCurrentAccount()) {
        _clearForAccountChange();
        return false;
      }

      setState(() {
        _entries = _sortEntries(entries);
        _isLoading = false;
        _hasLoadError = false;
      });
      return true;
    } on GratitudeAccountChangedException {
      _clearForAccountChange();
      return false;
    } on Exception catch (error) {
      debugPrint('Gratitude history loading failed (${error.runtimeType}).');
      if (!mounted ||
          generation != _loadGeneration ||
          accountGeneration != _accountGeneration) {
        return false;
      }
      if (!_hasCurrentAccount()) {
        _clearForAccountChange();
        return false;
      }

      setState(() {
        _isLoading = false;
        _hasLoadError = true;
      });
      return false;
    }
  }

  Future<void> _saveDraft() async {
    if (_isBusy || _isLoading || _pendingSave != null) return;
    if (!_hasCurrentAccount()) {
      _clearForAccountChange();
      return;
    }

    final draftSnapshot = _textController.text;
    final content = draftSnapshot.trim();
    if (content.isEmpty) {
      setState(() {
        _validationError = 'Write a little, or leave this moment for later.';
      });
      return;
    }

    final pending = _PendingSave(
      content: content,
      draftSnapshot: draftSnapshot,
      clientRequestId: _service.createClientRequestId(),
    );
    setState(() {
      _pendingSave = pending;
      _saveError = null;
      _validationError = null;
    });
    await _submitPendingSave(pending);
  }

  Future<void> _retryPendingSave() async {
    final pending = _pendingSave;
    if (pending == null || _isBusy || _isLoading) return;
    await _submitPendingSave(pending);
  }

  Future<void> _submitPendingSave(_PendingSave pending) async {
    if (!_hasCurrentAccount()) {
      _clearForAccountChange();
      return;
    }

    final accountGeneration = _accountGeneration;
    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      await _service.saveEntry(
        content: pending.content,
        clientRequestId: pending.clientRequestId,
      );
    } on GratitudeAccountChangedException {
      _clearForAccountChange();
      return;
    } on GratitudeRequestIdConflictException {
      if (!_isCurrentOperation(accountGeneration)) return;
      setState(() {
        _isSaving = false;
        _saveError =
            'We could not confirm that earlier save. Your draft is still here.';
      });
      return;
    } on Exception catch (error) {
      debugPrint('Gratitude save failed (${error.runtimeType}).');
      if (!_isCurrentOperation(accountGeneration)) return;
      setState(() {
        _isSaving = false;
        _saveError =
            'We could not confirm the save. Your text is safe; please retry.';
      });
      return;
    }

    if (!_isCurrentOperation(accountGeneration)) return;

    final shouldClearDraft = _textController.text == pending.draftSnapshot;
    if (shouldClearDraft) {
      _textController.clear();
    }
    setState(() {
      _pendingSave = null;
      _isSaving = false;
      _saveError = null;
    });

    final historyRefreshed = await _loadEntries();
    if (!_isCurrentOperation(accountGeneration)) return;

    final message = !historyRefreshed
        ? 'Your gratitude was saved, but your history could not refresh. Tap Retry to reload.'
        : shouldClearDraft
        ? 'Your gratitude has been saved.'
        : 'Your entry was saved. Your newer draft is still here.';
    _showMessage(message);
  }

  bool _isCurrentOperation(int accountGeneration) =>
      mounted &&
      accountGeneration == _accountGeneration &&
      _hasCurrentAccount();

  List<GratitudeEntry> _sortEntries(List<GratitudeEntry> entries) {
    final sorted = List<GratitudeEntry>.of(entries);
    sorted.sort((a, b) {
      final byCreatedAt = b.createdAt.compareTo(a.createdAt);
      return byCreatedAt != 0 ? byCreatedAt : b.id.compareTo(a.id);
    });
    return sorted;
  }

  Future<void> _confirmDelete(GratitudeEntry entry) async {
    if (_isBusy || !_hasCurrentAccount()) {
      if (!_hasCurrentAccount()) _clearForAccountChange();
      return;
    }

    final colors = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.delete_outline_rounded, color: colors.error),
        title: const Text('Remove this moment?'),
        content: const Text(
          'This gratitude entry will be permanently removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: colors.error),
            child: const Text('Delete entry'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;
    if (!_hasCurrentAccount()) {
      _clearForAccountChange();
      return;
    }

    final accountGeneration = _accountGeneration;
    setState(() {
      _deletingEntryId = entry.id;
    });

    try {
      await _service.deleteEntry(entry.id);
    } on GratitudeAccountChangedException {
      _clearForAccountChange();
      return;
    } on Exception catch (error) {
      debugPrint('Gratitude deletion failed (${error.runtimeType}).');
      if (!_isCurrentOperation(accountGeneration)) return;
      setState(() {
        _deletingEntryId = null;
      });
      _showMessage(
        'We could not confirm deletion. Refresh your moments before trying again.',
      );
      return;
    }

    if (!_isCurrentOperation(accountGeneration)) return;
    setState(() {
      _entries = _entries.where((item) => item.id != entry.id).toList();
      _deletingEntryId = null;
    });
    _showMessage('Gratitude entry deleted.');
  }

  Future<void> _confirmLeaving() async {
    if (_isConfirmingLeave) return;
    if (_isSaving) {
      _showMessage('Please wait while this save is being confirmed.');
      return;
    }

    _isConfirmingLeave = true;
    try {
      final shouldLeave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.edit_note_rounded),
          title: const Text('Leave this moment?'),
          content: const Text(
            'Your draft or an earlier save is unresolved. Leaving clears '
            'this screen’s draft and retry details.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep writing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Leave screen'),
            ),
          ],
        ),
      );

      if (!mounted || shouldLeave != true) return;
      _textController.clear();
      setState(() {
        _pendingSave = null;
        _allowPop = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    } finally {
      _isConfirmingLeave = false;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _accountGeneration++;
    _loadGeneration++;
    _authSubscription?.cancel();
    _textController
      ..removeListener(_handleTextChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return PopScope<void>(
      canPop: (!_hasUnresolvedDraft && !_isSaving) || _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _hasUnresolvedDraft) {
          _confirmLeaving();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Gratitude')),
        body: SafeArea(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(Space.lg),
            children: [
              Text(
                'A little gratitude.',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: Space.xs),
              Text(
                'Even the smallest moments are worth remembering.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Space.lg),
              Text(
                'What are you grateful for today?',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: Space.sm),
              TextField(
                controller: _textController,
                enabled: !_accountChanged,
                minLines: 5,
                maxLines: 9,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(
                  labelText: 'Your gratitude',
                  hintText: "Today, I'm grateful for...",
                  helperText: 'Write as much or as little as you like.',
                  errorText: _validationError,
                  alignLabelWithHint: true,
                  filled: true,
                  fillColor: colors.surface,
                  border: OutlineInputBorder(
                    borderRadius: Corner.mediumRadius,
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: Corner.mediumRadius,
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: Corner.mediumRadius,
                    borderSide: BorderSide(color: colors.primary, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: Space.md),
              PrimaryButton(
                premium: true,
                text: _isSaving
                    ? 'Saving...'
                    : _pendingSave == null
                    ? 'Save my gratitude'
                    : _textController.text.trim() == _pendingSave!.content
                    ? 'Retry save'
                    : 'Retry previous save',
                icon: _isSaving ? Icons.hourglass_top : Icons.favorite_border,
                onPressed: _isBusy || _isLoading || _accountChanged
                    ? null
                    : _pendingSave == null
                    ? _saveDraft
                    : _retryPendingSave,
              ),
              if (_pendingSave != null &&
                  _textController.text.trim() != _pendingSave!.content) ...[
                const SizedBox(height: Space.sm),
                Text(
                  'Your current draft will stay here while we retry the earlier save.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              if (_saveError != null) ...[
                const SizedBox(height: Space.sm),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _saveError!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: Space.xxl),
              Text(
                'Moments to remember.',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: Space.md),
              if (_accountChanged)
                _buildAccountChangedState(theme, colors)
              else if (_isLoading && _entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: Space.xl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_hasLoadError && _entries.isEmpty)
                _buildLoadError(theme, colors)
              else if (_entries.isEmpty)
                _buildEmptyState(theme, colors)
              else ...[
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.only(bottom: Space.sm),
                    child: LinearProgressIndicator(),
                  ),
                if (_hasLoadError) _buildLoadError(theme, colors),
                ..._entries.map(
                  (entry) => _buildEntryCard(entry, theme, colors),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, ColorScheme colors) {
    return Card(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: Corner.cardRadius,
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          children: [
            Icon(Icons.spa_outlined, size: 36, color: colors.primary),
            const SizedBox(height: Space.sm),
            Text(
              'No moments saved yet.',
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: Space.xs),
            Text(
              'There is no right way to begin. Add an entry whenever you feel ready.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadError(ThemeData theme, ColorScheme colors) {
    return Card(
      color: colors.surface,
      child: Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Column(
          children: [
            Icon(Icons.cloud_off_outlined, color: colors.error, size: 28),
            const SizedBox(height: Space.sm),
            Text(
              "We couldn't load your gratitude entries.",
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: Space.xs),
            Text(
              _entries.isEmpty
                  ? 'Check your connection and try again.'
                  : 'Your previously loaded moments are still shown.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            TextButton.icon(
              onPressed: _isBusy || _isLoading ? null : _loadEntries,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountChangedState(ThemeData theme, ColorScheme colors) {
    return Card(
      color: colors.surface,
      child: Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Text(
          'Your account changed. Reopen Gratitude to view its entries.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface),
        ),
      ),
    );
  }

  Widget _buildEntryCard(
    GratitudeEntry entry,
    ThemeData theme,
    ColorScheme colors,
  ) {
    final localDate = entry.createdAt.toLocal();
    return Card(
      key: ValueKey(entry.id),
      color: colors.surface,
      margin: const EdgeInsets.only(bottom: Space.sm),
      shape: RoundedRectangleBorder(
        borderRadius: Corner.cardRadius,
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.content,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurface,
                height: 1.55,
              ),
            ),
            const SizedBox(height: Space.sm),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _formatDateTime(localDate),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete gratitude entry',
                  onPressed: _isBusy ? null : () => _confirmDelete(entry),
                  icon: _deletingEntryId == entry.id
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.error,
                          ),
                        )
                      : Icon(Icons.delete_outline_rounded, color: colors.error),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDateTime(DateTime localDate) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = localDate.hour % 12 == 0 ? 12 : localDate.hour % 12;
    final minute = localDate.minute.toString().padLeft(2, '0');
    final period = localDate.hour < 12 ? 'AM' : 'PM';
    return '${months[localDate.month - 1]} ${localDate.day}, '
        '${localDate.year} • $hour:$minute $period';
  }
}

class _PendingSave {
  const _PendingSave({
    required this.content,
    required this.draftSnapshot,
    required this.clientRequestId,
  });

  final String content;
  final String draftSnapshot;
  final String clientRequestId;
}
