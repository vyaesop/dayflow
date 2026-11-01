import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';
import '../core/auth/auth_controller.dart';
import '../core/models/models.dart';
import '../core/theme/tokens.dart';
import '../ui/widgets/df_misc.dart';
import 'l10n.dart';

const _storageKey = 'dayflow.language';

/// A language chosen on this device while signed out (the welcome screen's
/// globe button). Persisted best-effort; the profile's language wins once a
/// session exists.
class DeviceLanguageController extends Notifier<String?> {
  DeviceLanguageController({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  String? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final stored = await _storage.read(key: _storageKey);
      if (stored != null && state == null) state = stored;
    } catch (_) {
      // Storage unavailable (tests, some web contexts) — device locale it is.
    }
  }

  Future<void> set(String? code) async {
    state = code;
    try {
      if (code == null) {
        await _storage.delete(key: _storageKey);
      } else {
        await _storage.write(key: _storageKey, value: code);
      }
    } catch (_) {}
  }
}

final deviceLanguageProvider = NotifierProvider<DeviceLanguageController, String?>(DeviceLanguageController.new);

/// The locale the app renders in: the signed-in user's `language`, else the
/// language picked on this device, else null — which lets [MaterialApp] match
/// the device locale against `supportedLocales`.
final appLocaleProvider = Provider<Locale?>((ref) {
  final auth = ref.watch(authControllerProvider);
  if (auth is SignedIn) {
    final fromProfile = supportedLocaleFor(auth.me.language);
    if (fromProfile != null) return fromProfile;
  }
  return supportedLocaleFor(ref.watch(deviceLanguageProvider));
});

/// Saves [code] as the app language: on the profile when signed in (so it
/// follows the user to other devices), and on this device either way.
Future<void> setAppLanguage(WidgetRef ref, String code) async {
  await ref.read(deviceLanguageProvider.notifier).set(code);
  final auth = ref.read(authControllerProvider);
  if (auth is! SignedIn) return;
  final json = await ApiClient.instance.patch('/me', body: {'language': code});
  ref.read(authControllerProvider.notifier).updateMe(Me.fromJson(json));
}

/// Bottom sheet listing the supported languages; picking one applies and
/// saves it.
Future<void> showLanguagePicker(BuildContext context, WidgetRef ref) async {
  final current = Localizations.localeOf(context).languageCode;
  final picked = await showModalBottomSheet<String>(
    context: context,
    builder: (sheetContext) {
      final l10n = sheetContext.l10n;
      return SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(DfSpacing.md),
            child: Text(l10n.languageTitle, style: Theme.of(sheetContext).textTheme.titleMedium),
          ),
          for (final code in supportedLanguageCodes)
            ListTile(
              key: ValueKey('language-$code'),
              title: Text(languageName(l10n, code)),
              trailing: code == current ? const Icon(Icons.check_rounded, color: DfColors.primary) : null,
              selected: code == current,
              onTap: () => Navigator.pop(sheetContext, code),
            ),
          const SizedBox(height: DfSpacing.xs),
        ]),
      );
    },
  );
  if (picked == null || picked == current || !context.mounted) return;
  try {
    await setAppLanguage(ref, picked);
    if (context.mounted) showDfToast(context, lookupAppLocalizations(Locale(picked)).languageSaved);
  } on ApiException catch (e) {
    if (context.mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
  }
}

/// Settings row: "Language · English ›".
class LanguageTile extends ConsumerWidget {
  const LanguageTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final code = Localizations.localeOf(context).languageCode;
    return ListTile(
      key: const ValueKey('language-tile'),
      leading: const Icon(Icons.language_rounded),
      title: Text(l10n.languageTitle),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(languageName(l10n, code), style: Theme.of(context).textTheme.bodySmall),
        const Icon(Icons.chevron_right_rounded, color: DfColors.textTertiary),
      ]),
      onTap: () => showLanguagePicker(context, ref),
    );
  }
}
