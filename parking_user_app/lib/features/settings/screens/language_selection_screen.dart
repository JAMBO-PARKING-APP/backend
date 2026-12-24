import 'package:flutter/material.dart';
import 'package:parking_user_app/core/localizations.dart';
import 'package:parking_user_app/core/settings_provider.dart';
import 'package:provider/provider.dart';

class LanguageSelectionScreen extends StatelessWidget {
  const LanguageSelectionScreen({super.key, this.allowBack = false});

  final bool allowBack;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: allowBack ? AppBar(title: Text(l10n.chooseLanguage)) : null,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              l10n.chooseLanguage,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(l10n.languageCanChange),
            const SizedBox(height: 16),
            RadioGroup<String>(
              groupValue: settings.currentLocale.languageCode,
              onChanged: (code) async {
                if (code == null) return;
                await settings.setLanguage(Locale(code));
                if (allowBack && context.mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: Column(
                children: [
                  for (final entry in SettingsProvider.languageNames.entries)
                    Card(
                      child: RadioListTile<String>(
                        value: entry.key,
                        title: Text(entry.value),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
