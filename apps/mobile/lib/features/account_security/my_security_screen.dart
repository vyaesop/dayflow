import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../admin/admin_api.dart';
import '../admin/admin_common.dart';
import '../admin/admin_security.dart';
import 'security_api.dart';
import 'two_factor_widgets.dart';

final mySessionsProvider = FutureProvider.autoDispose<List<SessionInfo>>((ref) => ref.watch(accountSecurityApiProvider).sessions());
final myTwoFactorProvider = FutureProvider.autoDispose<TwoFactorStatus>((ref) => ref.watch(accountSecurityApiProvider).twoFactor());

/// Settings → Security: my sessions (sign out one / all others), two-factor
/// authentication (enrol, recovery codes, turn off).
class MySecurityScreen extends ConsumerWidget {
  const MySecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.acctSecurityTitle),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/settings')),
      ),
      body: DfMaxWidth(
        child: ListView(
          key: const ValueKey('my-security'),
          padding: const EdgeInsets.all(DfSpacing.md),
          children: const [_TwoFactorCard(), _SessionsCard()],
        ),
      ),
    );
  }
}

class _TwoFactorCard extends ConsumerWidget {
  const _TwoFactorCard();

  Future<String?> _askCode(BuildContext context, {required String title, bool allowPassword = false}) async {
    final l10n = context.l10n;
    final controller = TextEditingController();
    var usePassword = false;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const ValueKey('ask-code'),
                controller: controller,
                autofocus: true,
                obscureText: usePassword,
                decoration: InputDecoration(labelText: usePassword ? l10n.authPasswordLabel : l10n.acctCodeOrRecovery),
              ),
              if (allowPassword)
                TextButton(
                  onPressed: () => setState(() => usePassword = !usePassword),
                  child: Text(usePassword ? l10n.acctUseCodeInstead : l10n.acctUsePasswordInstead),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.commonCancel)),
            TextButton(
              key: const ValueKey('ask-code-ok'),
              onPressed: () => Navigator.pop(dialogContext, '${usePassword ? 'p' : 'c'}:${controller.text.trim()}'),
              child: Text(l10n.acct2faVerify),
            ),
          ],
        ),
      ),
    );
    return result == null || result.length <= 2 ? null : result;
  }

  Future<void> _enroll(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(context: context, barrierDismissible: false, builder: (_) => const TwoFactorEnrollDialog());
    ref.invalidate(myTwoFactorProvider);
  }

  Future<void> _regenerate(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final answer = await _askCode(context, title: l10n.acctRecoveryRegenerate);
    if (answer == null || !context.mounted) return;
    try {
      final codes = await ref.read(accountSecurityApiProvider).regenerateCodes(answer.substring(2));
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.acctRecoveryTitle),
          content: SizedBox(
            width: 420,
            child: RecoveryCodesView(codes: codes, onDone: () => Navigator.pop(dialogContext)),
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) showAdminError(context, e);
    }
    ref.invalidate(myTwoFactorProvider);
  }

  Future<void> _disable(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final answer = await _askCode(context, title: l10n.acct2faDisable, allowPassword: true);
    if (answer == null || !context.mounted) return;
    final value = answer.substring(2);
    try {
      await ref
          .read(accountSecurityApiProvider)
          .disable(password: answer.startsWith('p:') ? value : null, code: answer.startsWith('c:') ? value : null);
      if (context.mounted) showDfToast(context, l10n.acct2faDisabled);
    } catch (e) {
      if (context.mounted) showAdminError(context, e);
    }
    ref.invalidate(myTwoFactorProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final status = ref.watch(myTwoFactorProvider);
    return AdminCard(
      key: const ValueKey('my-2fa'),
      title: l10n.acct2faTitle,
      subtitle: l10n.acct2faBlurb,
      child: adminAsync(
        context,
        status,
        retry: () => ref.invalidate(myTwoFactorProvider),
        data: (s) {
          if (!s.enabled) {
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: DfButton(
                key: const ValueKey('2fa-enroll'),
                label: l10n.acct2faTurnOn,
                expand: false,
                height: 40,
                onPressed: () => _enroll(context, ref),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AdminBadge(label: l10n.adm2faOn, color: DfColors.success),
                  const SizedBox(width: DfSpacing.xs),
                  Expanded(child: Text(l10n.acctRecoveryRemaining(s.recoveryCodesRemaining), style: text.bodySmall)),
                ],
              ),
              const SizedBox(height: DfSpacing.sm),
              Wrap(
                spacing: DfSpacing.sm,
                runSpacing: DfSpacing.xs,
                children: [
                  OutlinedButton(
                    key: const ValueKey('2fa-regenerate'),
                    onPressed: () => _regenerate(context, ref),
                    child: Text(l10n.acctRecoveryRegenerate),
                  ),
                  TextButton(
                    key: const ValueKey('2fa-disable'),
                    onPressed: () => _disable(context, ref),
                    child: Text(l10n.acct2faDisable, style: const TextStyle(color: DfColors.danger)),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Enrolment: QR + manual secret → confirm with a code → recovery codes.
class TwoFactorEnrollDialog extends ConsumerStatefulWidget {
  const TwoFactorEnrollDialog({super.key});

  @override
  ConsumerState<TwoFactorEnrollDialog> createState() => _TwoFactorEnrollDialogState();
}

class _TwoFactorEnrollDialogState extends ConsumerState<TwoFactorEnrollDialog> {
  TotpEnrollment? _enrollment;
  List<String>? _codes;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final e = await ref.read(accountSecurityApiProvider).enroll();
      if (mounted) setState(() => _enrollment = e);
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    }
  }

  Future<void> _confirm(String code) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final codes = await ref.read(accountSecurityApiProvider).enable(code);
      if (mounted) setState(() => _codes = codes);
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Widget body;
    if (_codes != null) {
      body = RecoveryCodesView(codes: _codes!, onDone: () => Navigator.pop(context));
    } else if (_enrollment != null) {
      body = TotpEnrollPanel(enrollment: _enrollment!, onSubmit: _confirm, error: _error, busy: _busy);
    } else if (_error != null) {
      body = Text(_error!, style: const TextStyle(color: DfColors.danger));
    } else {
      body = const Center(child: CircularProgressIndicator());
    }
    return AlertDialog(
      key: const ValueKey('2fa-enroll-dialog'),
      title: Text(_codes != null ? l10n.acctRecoveryTitle : l10n.acct2faTurnOn),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: body)),
      actions: [if (_codes == null) TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel))],
    );
  }
}

class _SessionsCard extends ConsumerWidget {
  const _SessionsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sessions = ref.watch(mySessionsProvider);
    return AdminCard(
      key: const ValueKey('my-sessions'),
      title: l10n.acctSessionsTitle,
      subtitle: l10n.acctSessionsBlurb,
      child: adminAsync(
        context,
        sessions,
        retry: () => ref.invalidate(mySessionsProvider),
        data: (list) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  key: const ValueKey('revoke-others'),
                  onPressed: () async {
                    if (!await confirmAdmin(context, title: l10n.acctSignOutOthers, body: l10n.acctSignOutOthersBody, action: l10n.acctSignOut)) {
                      return;
                    }
                    try {
                      final n = await ref.read(accountSecurityApiProvider).revokeOthers();
                      if (context.mounted) showDfToast(context, l10n.admSessionsRevoked(n));
                    } catch (e) {
                      if (context.mounted) showAdminError(context, e);
                    }
                    ref.invalidate(mySessionsProvider);
                  },
                  child: Text(l10n.acctSignOutOthers),
                ),
              ),
              for (final s in list)
                SessionTile(
                  session: s,
                  onRevoke: s.current
                      ? null
                      : () async {
                          try {
                            await ref.read(accountSecurityApiProvider).revokeSession(s.id);
                          } catch (e) {
                            if (context.mounted) showAdminError(context, e);
                          }
                          ref.invalidate(mySessionsProvider);
                        },
                ),
            ],
          );
        },
      ),
    );
  }
}
