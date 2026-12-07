import 'package:flutter/material.dart';

import 'information_screens.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({
    super.key,
    required this.openProfile,
    required this.password,
    required this.deletion,
  });

  final VoidCallback openProfile;
  final Widget password;
  final Widget deletion;

  @override
  Widget build(BuildContext context) => InformationPage(
    title: 'Privacy',
    children: [
      const InformationSection(
        'Information in your account',
        'Your profile and authentication information are linked to your account. Private journal and gratitude entries, mood and meditation history, and affirmation favorites are stored with your account.',
      ),
      const InformationSection(
        'Information on this device',
        'Your sign-in session, appearance choice and reminder preferences are stored locally. Wellness reminders use generic wording.',
      ),
      const InformationSection(
        'Manage your information',
        'Manage journal and gratitude entries in their histories and remove favorites in Affirmations. Use the controls below for your profile, password and account deletion.',
      ),
      ListTile(
        title: const Text('Profile'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: openProfile,
      ),
      for (final (label, page) in [
        ('Change password', password),
        ('Delete account', deletion),
      ])
        ListTile(
          title: Text(label),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => openSettingsPage(context, page),
        ),
      ...legalLinks(context),
    ],
  );
}
