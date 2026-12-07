import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum LegalDocument {
  privacy('Privacy policy'),
  terms('Terms of use'),
  wellness('Wellness disclaimer');

  const LegalDocument(this.title);
  final String title;
}

void openSettingsPage(BuildContext context, Widget page) {
  Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));
}

class InformationPage extends StatelessWidget {
  const InformationPage({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: children,
      ),
    ),
  );
}

class InformationSection extends StatelessWidget {
  const InformationSection(this.title, this.body, {super.key});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        const SizedBox(height: 6),
        Text(body, style: Theme.of(context).textTheme.bodyLarge),
      ],
    ),
  );
}

class LegalScreen extends StatelessWidget {
  const LegalScreen(this.document, {super.key});

  final LegalDocument document;

  @override
  Widget build(BuildContext context) => InformationPage(
    title: document.title,
    children: switch (document) {
      LegalDocument.privacy => const [
        InformationSection(
          'Draft for review',
          'This draft describes the app’s current data practices. The publication version is pending review.',
        ),
        InformationSection(
          'Account and wellness information',
          'MindfulSpace uses your email address and authentication information to provide sign-in and account recovery. Your profile name, journal and gratitude entries, mood records, meditation history and affirmation favorites are associated with your account. The app uses these records to show your history, reflections and progress.',
        ),
        InformationSection(
          'Authentication and storage',
          'Supabase provides authentication and hosts the account and wellness database. Account emails are sent through the project’s authentication email service.',
        ),
        InformationSection(
          'Preferences on this device',
          'The app stores sign-in session information, your appearance choice and account-specific reminder preferences on this device. If you enable reminders, Android schedules and delivers generic notifications.',
        ),
        InformationSection(
          'Sharing an affirmation',
          'If you choose to share an affirmation, Android opens its share sheet. The app or recipient you select receives the affirmation text.',
        ),
        InformationSection(
          'Managing your information',
          'You can edit your profile, manage journal and gratitude entries, remove affirmation favorites and adjust preferences. Settings shows whether account deletion is available. Retention for backups and operational records and a privacy contact will be confirmed before publication.',
        ),
      ],
      LegalDocument.terms => const [
        InformationSection(
          'Draft for review',
          'These draft terms are pending review before publication.',
        ),
        InformationSection(
          'Using MindfulSpace',
          'MindfulSpace provides tools for general wellness and personal reflection. Keep your sign-in details private and use the app only for your own account.',
        ),
        InformationSection(
          'Acceptable use',
          'Respect other people’s privacy and rights. Do not attempt to access accounts or data without permission, interfere with the service or use it unlawfully.',
        ),
        InformationSection(
          'Content',
          'Respect the rights of the people who created the app, its design and its available content. Your own journal and reflection entries remain your content.',
        ),
        InformationSection(
          'Availability and account closure',
          'Some features depend on connectivity and service availability. You may stop using MindfulSpace at any time and can review account deletion availability in Settings. Availability, termination and any applicable limitations are subject to the final terms and applicable law.',
        ),
      ],
      LegalDocument.wellness => const [
        InformationSection(
          'General wellness',
          'MindfulSpace offers tools for general wellness and self-reflection. It does not diagnose, treat or cure medical or mental-health conditions and does not replace care from a qualified professional.',
        ),
        InformationSection(
          'Getting support',
          'MindfulSpace is not an emergency response service. If you are experiencing an emergency or need immediate help, contact your local emergency services or seek appropriate professional support.',
        ),
      ],
    },
  );
}

List<Widget> legalLinks(BuildContext context) => [
  for (final document in LegalDocument.values)
    ListTile(
      title: Text(document.title),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => openSettingsPage(context, LegalScreen(document)),
    ),
];

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final Future<Map<String, Object?>?> _version = _readVersion();

  Future<Map<String, Object?>?> _readVersion() async {
    try {
      return await const MethodChannel(
        'mindfulspace/package',
      ).invokeMapMethod<String, Object?>('version');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => InformationPage(
    title: 'About MindfulSpace',
    children: [
      const InformationSection(
        'MindfulSpace',
        'A space for personal reflection, with journaling, mood check-ins, meditation and guided breathing.',
      ),
      FutureBuilder(
        future: _version,
        builder: (context, snapshot) {
          final version = snapshot.data?['version'];
          final build = snapshot.data?['build'];
          return version == null || build == null
              ? const SizedBox.shrink()
              : Text('Version $version (build $build)');
        },
      ),
      ...legalLinks(context),
    ],
  );
}
