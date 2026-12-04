import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';

/// Shared pieces of the admin console and the account security screens.

/// The stable `code` of an API error body, if any.
String? apiErrorCode(Object error) => error is ApiException ? error.data?['code'] as String? : null;

/// A localized message for the identity/platform error codes an admin can
/// fix; anything else shows the server's message. Kept small and local until
/// the shared error-code helper lands.
String adminErrorText(BuildContext context, Object error) {
  final l10n = context.l10n;
  final data = error is ApiException ? error.data : null;
  return switch (apiErrorCode(error)) {
    'invalid_cidr' => l10n.admErrInvalidCidr(((data?['invalid'] as List<dynamic>?) ?? const []).join(', ')),
    'ip_allowlist_excludes_you' => l10n.admErrExcludesYou('${data?['yourIp'] ?? '?'}'),
    'oidc_discovery_failed' => l10n.admErrOidcDiscovery,
    'metadata_invalid' => l10n.admErrSamlMetadata,
    'no_verified_domain' => l10n.admErrNoVerifiedDomain,
    'txt_record_not_found' => l10n.admErrTxtNotFound,
    'domain_claimed' => l10n.admErrDomainClaimed,
    'last_verified_domain' => l10n.admErrLastVerifiedDomain,
    'challenge_failed' => l10n.admErrWebhookChallenge,
    'invalid_url' => l10n.admErrInvalidUrl,
    'feature_disabled' => l10n.admErrFeatureDisabled,
    'invalid_code' => l10n.acctErrInvalidCode,
    '2fa_locked' => l10n.acctErr2faLocked,
    'invalid_password' => l10n.acctErrInvalidPassword,
    _ => error is ApiException ? error.message : '$error',
  };
}

void showAdminError(BuildContext context, Object error) =>
    showDfToast(context, adminErrorText(context, error), icon: Icons.error_outline_rounded);

/// Loading / error (with retry) / data for an [AsyncValue].
Widget adminAsync<T>(BuildContext context, AsyncValue<T> value, {required VoidCallback retry, required Widget Function(T data) data}) {
  return switch (value) {
    AsyncData(:final value) => data(value),
    AsyncError(:final error) => AdminErrorView(error: error, onRetry: retry),
    _ => const Padding(padding: EdgeInsets.all(DfSpacing.xl), child: Center(child: CircularProgressIndicator())),
  };
}

class AdminErrorView extends StatelessWidget {
  const AdminErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(DfSpacing.xl),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.cloud_off_rounded, size: 30, color: DfColors.textTertiary),
        const SizedBox(height: DfSpacing.sm),
        Text(adminErrorText(context, error), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: DfSpacing.md),
        DfButton(label: context.l10n.commonTryAgain, variant: DfButtonVariant.tonal, expand: false, onPressed: onRetry),
      ]),
    );
  }
}

/// A titled card section of an admin page.
class AdminCard extends StatelessWidget {
  const AdminCard({super.key, required this.title, required this.child, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: DfSpacing.md),
      child: DfCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(header: true, child: Text(title, style: text.titleMedium)),
                if (subtitle != null) ...[
                  const SizedBox(height: DfSpacing.xxs),
                  Text(subtitle!, style: text.bodySmall),
                ],
              ]),
            ),
            ?trailing,
          ]),
          const SizedBox(height: DfSpacing.sm),
          child,
        ]),
      ),
    );
  }
}

/// A read-only value with a copy button (callback URLs, DNS records, secrets).
class CopyField extends StatelessWidget {
  const CopyField({super.key, required this.label, required this.value, this.monospace = true});

  final String label;
  final String value;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: DfSpacing.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: text.labelMedium),
        const SizedBox(height: DfSpacing.xxs),
        Container(
          decoration: BoxDecoration(
            color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
            borderRadius: BorderRadius.circular(DfRadius.sm),
          ),
          padding: const EdgeInsetsDirectional.only(start: DfSpacing.sm),
          child: Row(children: [
            Expanded(
              child: SelectableText(
                value,
                style: text.bodySmall?.copyWith(fontFamily: monospace ? 'monospace' : null, fontFamilyFallback: const ['Courier']),
              ),
            ),
            IconButton(
              tooltip: context.l10n.commonCopy,
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () => copyToClipboard(context, value),
            ),
          ]),
        ),
      ]),
    );
  }
}

Future<void> copyToClipboard(BuildContext context, String value) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (context.mounted) showDfToast(context, context.l10n.admCopied);
}

/// Shows a secret exactly once (API token, webhook signing secret, SCIM
/// token) with copy, and makes the admin acknowledge before closing.
Future<void> showSecretOnce(BuildContext context, {required String title, required String secret, String? note}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      final l10n = dialogContext.l10n;
      return AlertDialog(
        key: const ValueKey('secret-once'),
        title: Text(title, style: Theme.of(dialogContext).textTheme.titleMedium),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Icon(Icons.warning_amber_rounded, color: DfColors.statusAmber, size: 20),
              const SizedBox(width: DfSpacing.xs),
              Expanded(child: Text(note ?? l10n.admSecretShownOnce, style: Theme.of(dialogContext).textTheme.bodySmall)),
            ]),
            const SizedBox(height: DfSpacing.sm),
            CopyField(key: const ValueKey('secret-value'), label: l10n.admSecret, value: secret),
          ]),
        ),
        actions: [
          TextButton(
            key: const ValueKey('secret-ack'),
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.admSecretSaved),
          ),
        ],
      );
    },
  );
}

/// A yes/no confirmation; [danger] colors the action red.
Future<bool> confirmAdmin(BuildContext context, {required String title, required String body, required String action, bool danger = true}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title, style: Theme.of(dialogContext).textTheme.titleMedium),
      content: Text(body, style: Theme.of(dialogContext).textTheme.bodyMedium),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(dialogContext.l10n.commonCancel)),
        TextButton(
          key: const ValueKey('confirm-action'),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(action, style: danger ? const TextStyle(color: DfColors.danger) : null),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// A small colored label ("Active", "Disabled", "Verified").
class AdminBadge extends StatelessWidget {
  const AdminBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(DfRadius.pill),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
    );
  }
}

/// "1.4 MB".
String formatBytes(BuildContext context, int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${DfFormat.number(context, value, decimals: unit == 0 ? 0 : 1)} ${units[unit]}';
}

/// "Mar 4, 3:05 PM" in the user's calendar; a dash when unknown.
String adminDateTime(BuildContext context, DateTime? at) => at == null ? '—' : DfFormat.dateTime(context, at);

enum FileSaveOutcome { saved, copied, cancelled }

/// Saves a downloaded file where the platform can (a save dialog); text
/// falls back to the clipboard. Overridden in widget tests.
final adminFileSaverProvider = Provider<Future<FileSaveOutcome> Function(String fileName, List<int> bytes, {bool isText})>(
  (ref) => (fileName, bytes, {bool isText = false}) async {
    try {
      final ext = fileName.contains('.') ? fileName.split('.').last : 'bin';
      final path = await FilePicker.platform.saveFile(
        fileName: fileName,
        bytes: Uint8List.fromList(bytes),
        type: FileType.custom,
        allowedExtensions: [ext],
      );
      return path == null ? FileSaveOutcome.cancelled : FileSaveOutcome.saved;
    } catch (_) {
      if (!isText) rethrow;
      await Clipboard.setData(ClipboardData(text: utf8.decode(bytes)));
      return FileSaveOutcome.copied;
    }
  },
);

/// Saves a file and tells the user where it went.
Future<void> saveAdminFile(BuildContext context, WidgetRef ref, String fileName, List<int> bytes, {bool isText = false}) async {
  final l10n = context.l10n;
  try {
    final outcome = await ref.read(adminFileSaverProvider)(fileName, bytes, isText: isText);
    if (!context.mounted) return;
    switch (outcome) {
      case FileSaveOutcome.saved:
        showDfToast(context, l10n.admFileSaved(fileName));
      case FileSaveOutcome.copied:
        showDfToast(context, l10n.admFileCopied);
      case FileSaveOutcome.cancelled:
        break;
    }
  } catch (e) {
    if (context.mounted) showAdminError(context, e);
  }
}
