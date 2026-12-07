import 'package:flutter/material.dart';

import '../services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  final String userId;
  final DailyReminderService reminderService;

  const NotificationsScreen({
    super.key,
    required this.userId,
    required this.reminderService,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with WidgetsBindingObserver {
  bool _isLoading = true;
  bool _isBusy = false;
  int _generation = 0;
  ReminderStatus? _status;
  String? _operationError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  bool get _isCurrentAccount => mounted;

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _isLoading = true;
      _operationError = null;
    });
    try {
      await widget.reminderService.initialize();
      final status = await widget.reminderService
          .reconcile(widget.userId)
          .timeout(const Duration(seconds: 10));
      if (!_isCurrentAccount || generation != _generation) return;
      setState(() {
        _status = status;
        _isLoading = false;
      });
    } catch (_) {
      if (!_isCurrentAccount || generation != _generation) return;
      setState(() {
        _isLoading = false;
        _status = null;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isBusy) {
      _load();
    }
  }

  @override
  void didUpdateWidget(covariant NotificationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        !identical(oldWidget.reminderService, widget.reminderService)) {
      _generation++;
      setState(() {
        _status = null;
        _isBusy = false;
        _operationError = null;
      });
      _load();
    }
  }

  Future<void> _run(Future<ReminderStatus> Function() operation) async {
    if (_isBusy) return;
    final generation = ++_generation;
    setState(() {
      _isBusy = true;
      _operationError = null;
    });
    try {
      final status = await operation().timeout(const Duration(seconds: 10));
      if (mounted && generation == _generation) {
        setState(() => _status = status);
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(
          () => _operationError =
              'The reminder change could not be confirmed. Check Android notification settings and retry.',
        );
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _isBusy = false);
    }
  }

  Future<void> _toggle(bool enabled) => _run(
    () => enabled
        ? widget.reminderService.enable(userId: widget.userId)
        : widget.reminderService.disable(userId: widget.userId),
  );

  Future<void> _pickTime() async {
    if (_isBusy) return;
    final userId = widget.userId;
    final service = widget.reminderService;
    final current = _status?.preferences;
    final initial = current == null
        ? ReminderPreferences.defaultTime
        : TimeOfDay(hour: current.hour, minute: current.minute);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'Daily reminder time',
    );
    if (picked == null ||
        !mounted ||
        widget.userId != userId ||
        !identical(widget.reminderService, service)) {
      return;
    }

    await _run(
      () => service.setTime(
        userId: userId,
        hour: picked.hour,
        minute: picked.minute,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = _status;
    final preferences =
        status?.preferences ??
        const ReminderPreferences(enabled: false, hour: 20, minute: 0);
    final time = TimeOfDay(hour: preferences.hour, minute: preferences.minute);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: [
                  Text(
                    'Daily wellness reminder',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choose an optional, gentle moment for a daily check-in.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  if (_operationError case final message?)
                    Semantics(liveRegion: true, child: Text(message)),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            secondary: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: colors.primaryContainer,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Icon(
                                Icons.notifications_active_outlined,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                            title: const Text('Daily reminder'),
                            subtitle: const Text(
                              'A gentle notification, once per day.',
                            ),
                            value: preferences.enabled,
                            onChanged: _isBusy ? null : _toggle,
                          ),
                          const Divider(),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.schedule_rounded,
                              color: colors.primary,
                            ),
                            title: const Text('Reminder time'),
                            subtitle: Text(time.format(context)),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: _isBusy ? null : _pickTime,
                          ),
                          if (_isBusy) ...[
                            const SizedBox(height: 12),
                            const LinearProgressIndicator(),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Status', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text(
                            _statusText(status, preferences),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          if (status?.message != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              status!.message!,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: status.permissionGranted
                                    ? colors.onSurfaceVariant
                                    : colors.error,
                              ),
                            ),
                          ],
                          if (status?.permissionGranted == false ||
                              status?.scheduled == false) ...[
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _isBusy ? null : _load,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Retry'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Reminders are optional and may arrive late or be affected by Android battery restrictions. No exact delivery time is guaranteed.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  String _statusText(ReminderStatus? status, ReminderPreferences preferences) {
    if (status == null) {
      return 'Reminder status could not be loaded.';
    }
    if (!preferences.enabled) {
      return 'Reminder is off.';
    }
    if (!status.permissionGranted) {
      return 'Reminder is enabled in preferences, but notification permission is denied.';
    }
    if (!status.scheduled) {
      return 'Reminder is enabled in preferences, but scheduling is not confirmed.';
    }
    return 'Daily reminder is scheduled.';
  }
}
