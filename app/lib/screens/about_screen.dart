import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';

const repoUrl = 'https://github.com/Torakushi/MakaGO';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;

    Widget section(String title, String body) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleSmall),
          const SizedBox(height: 4),
          Text(body, style: text.bodyMedium),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.about)),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Text('MakaGO', style: text.headlineSmall),
          ),
          // the GPLv3 section 7(b) term, in english on purpose
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'Based on MakaGO by Torakushi',
              style: text.titleMedium,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.link),
            title: const Text(repoUrl),
            onTap: () => launchUrl(
              Uri.parse(repoUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
          section(l10n.aboutCodeTitle, l10n.aboutCodeBody),
          section(l10n.aboutContentTitle, l10n.aboutContentBody),
          section(l10n.aboutPuzzlesTitle, l10n.aboutPuzzlesBody),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: Text(l10n.aboutThirdParty),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'MakaGO',
              applicationLegalese: 'Based on MakaGO by Torakushi\n$repoUrl',
            ),
          ),
        ],
      ),
    );
  }
}
