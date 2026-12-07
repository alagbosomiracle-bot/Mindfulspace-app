import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class ProfileScreen extends StatefulWidget {
  final AuthService authService;
  final String userId;

  const ProfileScreen({
    super.key,
    required this.authService,
    required this.userId,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  AuthProfile? _profile;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isEditing = false;
  int _loadGeneration = 0;
  String? _errorMessage;
  final TextEditingController _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  bool get _canUseProfile {
    if (!mounted) return false;
    if (widget.authService.currentSession?.user.id != widget.userId) {
      return false;
    }
    return true;
  }

  Future<void> _loadProfile() async {
    final generation = ++_loadGeneration;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await widget.authService.getProfile();
      if (!_canUseProfile ||
          generation != _loadGeneration ||
          (profile != null && profile.id != widget.userId)) {
        return;
      }

      setState(() {
        _profile = profile;
        _isLoading = false;
        _nameController.text = profile?.name ?? '';
      });
    } catch (_) {
      if (!_canUseProfile || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _profile = null;
        _isLoading = false;
        _errorMessage = "We couldn't load your profile. Please try again.";
      });
    }
  }

  Future<void> _saveName() async {
    if (_isSaving) return;

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() {
        _errorMessage = 'Enter a display name.';
      });
      return;
    }
    if (name.length > 50) {
      setState(() {
        _errorMessage = 'Keep the display name to 50 characters or fewer.';
      });
      return;
    }
    if (RegExp(r'[\r\n\t]').hasMatch(name)) {
      setState(() {
        _errorMessage = 'Enter a valid display name.';
      });
      return;
    }

    final previousName = _profile?.name;
    final generation = ++_loadGeneration;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final confirmedName = await widget.authService.updateProfileName(name);
      if (!_canUseProfile ||
          generation != _loadGeneration ||
          confirmedName != name) {
        return;
      }

      setState(() {
        _profile = AuthProfile(
          id: widget.userId,
          name: confirmedName,
          email: _profile?.email ?? '',
        );
        _isSaving = false;
        _isEditing = false;
        _nameController.text = confirmedName;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Display name updated.')));
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!_canUseProfile || generation != _loadGeneration) {
        return;
      }
      setState(() {
        _nameController.text = previousName ?? '';
        _isSaving = false;
        _errorMessage =
            "We couldn't update your display name. Please try again.";
      });
    }
  }

  void _cancelEditing() {
    setState(() {
      _isEditing = false;
      _nameController.text = _profile?.name ?? '';
      _errorMessage = null;
    });
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        !identical(oldWidget.authService, widget.authService)) {
      _loadGeneration++;
      _profile = null;
      _nameController.clear();
      _loadProfile();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = _profile?.name?.trim();
    final initials = name == null || name.isEmpty
        ? '?'
        : name
              .split(RegExp(r'\s+'))
              .where((part) => part.isNotEmpty)
              .take(2)
              .map((part) => part.substring(0, 1).toUpperCase())
              .join();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 38,
                            backgroundColor: colors.primaryContainer,
                            foregroundColor: colors.onPrimaryContainer,
                            child: Text(
                              initials,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: colors.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            name?.isNotEmpty == true
                                ? name!
                                : 'No display name',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _profile?.email ?? '',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_profile == null) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Text(
                              'Your profile could not be found.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Try again, or return to Settings.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: _loadProfile,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    Text(
                      'DISPLAY NAME',
                      style: theme.textTheme.labelMedium?.copyWith(
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_isEditing)
                              TextField(
                                controller: _nameController,
                                enabled: !_isSaving,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.done,
                                maxLength: 50,
                                decoration: const InputDecoration(
                                  labelText: 'Display name',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                onSubmitted: (_) =>
                                    _isSaving ? null : _saveName(),
                              )
                            else
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  Icons.person_outline_rounded,
                                  color: colors.primary,
                                ),
                                title: Text(
                                  name?.isNotEmpty == true
                                      ? name!
                                      : 'Add a display name',
                                  style: theme.textTheme.titleMedium,
                                ),
                                trailing: Icon(
                                  Icons.edit_outlined,
                                  color: colors.primary,
                                ),
                                onTap: () {
                                  setState(() {
                                    _isEditing = true;
                                    _errorMessage = null;
                                  });
                                },
                              ),
                            if (_isEditing) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _isSaving
                                          ? null
                                          : _cancelEditing,
                                      child: const Text('Cancel'),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: _isSaving ? null : _saveName,
                                      child: _isSaving
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Text('Save'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.error),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
