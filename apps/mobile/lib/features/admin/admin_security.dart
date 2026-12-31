import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import 'admin_api.dart';
import 'admin_common.dart';
import 'cidr.dart';

final adminPolicyProvider = FutureProvider.autoDispose<SecurityPolicy>((ref) => ref.watch(adminApiProvider).policy());
final adminSessionsProvider = FutureProvider.autoDispose<List<SessionInfo>>((ref) => ref.watch(adminApiProvider).accountSessions());

/// "Password", "SSO (SAML)", … for a session's sign-in method.
String authMethodLabel(AppLocalizations l10n, String method) => switch (method) {
      'password' => l10n.acctMethodPassword,
      'otp' => l10n.acctMethodOtp,
      'telegram' => l10n.acctMethodTelegram,
      'google' => l10n.acctMethodGoogle,
      'sso_oidc' => l10n.acctMethodSsoOidc,
      'sso_saml' => l10n.acctMethodSsoSaml,
      'signup' => l10n.acctMethodSignup,
      _ => l10n.acctMethodOther,
    };

/// Require-2FA, the (server-configured) password policy, the IP allowlist
/// and every active session of the organisation.
class AdminSecuritySection extends ConsumerWidget {
  const AdminSecuritySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policy = ref.watch(adminPolicyProvider);
    return adminAsync(context, policy, retry: () => ref.invalidate(adminPolicyProvider), data: (p) {
      return ListView(
        key: const ValueKey('admin-security'),
        padding: const EdgeInsets.all(DfSpacing.md),
        children: [
          _Require2faCard(policy: p),
          if (p.passwordMinLength != null) _PasswordPolicyCard(policy: p),
          IpAllowlistEditor(key: ValueKey('ip-editor-${p.updatedAt}'), policy: p),
          const _OrgSessionsCard(),
        ],
      );
    });
  }
}

class _Require2faCard extends ConsumerWidget {
  const _Require2faCard({required this.policy});

  final SecurityPolicy policy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return AdminCard(
      title: l10n.admRequire2fa,
      subtitle: l10n.admRequire2faBlurb,
      trailing: Switch(
        key: const ValueKey('require-2fa'),
        value: policy.require2fa,
        onChanged: (on) async {
          if (on && !await confirmAdmin(context, title: l10n.admRequire2fa, body: l10n.admRequire2faConfirm, action: l10n.admTurnOn, danger: false)) {
            return;
          }
          try {
            await ref.read(adminApiProvider).updatePolicy(require2fa: on);
            if (context.mounted) showDfToast(context, context.l10n.commonSaved);
          } catch (e) {
            if (context.mounted) showAdminError(context, e);
          }
          ref.invalidate(adminPolicyProvider);
        },
      ),
      child: Text(l10n.admRequire2faNote, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

class _PasswordPolicyCard extends StatelessWidget {
  const _PasswordPolicyCard({required this.policy});

  final SecurityPolicy policy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    Widget row(IconData icon, String label) => Padding(
          padding: const EdgeInsets.only(bottom: DfSpacing.xxs),
          child: Row(children: [Icon(icon, size: 18, color: DfColors.textSecondary), const SizedBox(width: DfSpacing.xs), Expanded(child: Text(label, style: text.bodyMedium))]),
        );
    return AdminCard(
      key: const ValueKey('password-policy'),
      title: l10n.admPasswordPolicy,
      subtitle: l10n.admPasswordPolicyBlurb,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        row(Icons.straighten_rounded, l10n.admPasswordMinLength(policy.passwordMinLength ?? 0)),
        row(Icons.history_rounded, l10n.admPasswordHistory(policy.passwordHistoryCount ?? 0)),
        row(Icons.gpp_maybe_outlined, policy.passwordBreachCheck == true ? l10n.admPasswordBreachOn : l10n.admPasswordBreachOff),
      ]),
    );
  }
}

/// Edits the IP allowlist: validates CIDR blocks as the API does and will
/// not save a list that leaves out the admin's own address (the server
/// refuses that too, with `ip_allowlist_excludes_you`).
class IpAllowlistEditor extends ConsumerStatefulWidget {
  const IpAllowlistEditor({super.key, required this.policy});

  final SecurityPolicy policy;

  @override
  ConsumerState<IpAllowlistEditor> createState() => _IpAllowlistEditorState();
}

class _IpAllowlistEditorState extends ConsumerState<IpAllowlistEditor> {
  late final List<String> _entries = [...widget.policy.ipAllowlist];
  final _input = TextEditingController();
  String? _inputError;
  String? _saveError;
  bool _saving = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  bool get _dirty => _entries.join(',') != widget.policy.ipAllowlist.join(',');
  bool get _excludesYou => _entries.isNotEmpty && !ipAllowedBy(widget.policy.yourIp, _entries);

  void _add([String? value]) {
    final l10n = context.l10n;
    final raw = (value ?? _input.text).trim();
    if (raw.isEmpty) return;
    final parts = raw.split(RegExp(r'[\s,;]+')).where((p) => p.isNotEmpty).toList();
    final bad = invalidCidrs(parts);
    if (bad.isNotEmpty) {
      setState(() => _inputError = l10n.admErrInvalidCidr(bad.join(', ')));
      return;
    }
    setState(() {
      for (final p in parts) {
        if (!_entries.contains(p)) _entries.add(p);
      }
      _input.clear();
      _inputError = null;
      _saveError = null;
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref.read(adminApiProvider).updatePolicy(ipAllowlist: _entries);
      if (mounted) showDfToast(context, context.l10n.commonSaved);
      ref.invalidate(adminPolicyProvider);
    } catch (e) {
      if (mounted) setState(() => _saveError = adminErrorText(context, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final yourIp = widget.policy.yourIp;
    return AdminCard(
      key: const ValueKey('ip-allowlist'),
      title: l10n.admIpAllowlist,
      subtitle: l10n.admIpAllowlistBlurb,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_entries.isEmpty)
          Text(l10n.admIpAllowlistEmpty, style: text.bodySmall)
        else
          Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xs, children: [
            for (final e in _entries)
              InputChip(
                key: ValueKey('ip-$e'),
                label: Text(e),
                onDeleted: () => setState(() {
                  _entries.remove(e);
                  _saveError = null;
                }),
              ),
          ]),
        const SizedBox(height: DfSpacing.sm),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              key: const ValueKey('ip-input'),
              controller: _input,
              decoration: InputDecoration(hintText: l10n.admIpHint, errorText: _inputError, isDense: true),
              onSubmitted: (_) => _add(),
            ),
          ),
          const SizedBox(width: DfSpacing.xs),
          TextButton(key: const ValueKey('ip-add'), onPressed: _add, child: Text(l10n.admAdd)),
        ]),
        if (yourIp != null) ...[
          const SizedBox(height: DfSpacing.xs),
          Row(children: [
            Expanded(child: Text(l10n.admYourIp(yourIp), style: text.bodySmall)),
            if (!ipAllowedBy(yourIp, _entries) || _entries.isEmpty)
              TextButton(key: const ValueKey('ip-add-mine'), onPressed: () => _add(yourIp), child: Text(l10n.admAddMyIp)),
          ]),
        ],
        if (_excludesYou)
          Padding(
            key: const ValueKey('ip-lockout-warning'),
            padding: const EdgeInsets.only(top: DfSpacing.xs),
            child: Text(l10n.admErrExcludesYou(yourIp ?? '?'), style: text.bodySmall?.copyWith(color: DfColors.danger)),
          ),
        if (_saveError != null)
          Padding(
            padding: const EdgeInsets.only(top: DfSpacing.xs),
            child: Text(_saveError!, key: const ValueKey('ip-save-error'), style: text.bodySmall?.copyWith(color: DfColors.danger)),
          ),
        const SizedBox(height: DfSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: DfButton(
            key: const ValueKey('ip-save'),
            label: l10n.commonSave,
            expand: false,
            height: 40,
            loading: _saving,
            onPressed: _dirty && !_excludesYou ? _save : null,
          ),
        ),
      ]),
    );
  }
}

class _OrgSessionsCard extends ConsumerWidget {
  const _OrgSessionsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sessions = ref.watch(adminSessionsProvider);
    return AdminCard(
      key: const ValueKey('org-sessions'),
      title: l10n.admOrgSessions,
      subtitle: l10n.admOrgSessionsBlurb,
      child: adminAsync(context, sessions, retry: () => ref.invalidate(adminSessionsProvider), data: (list) {
        if (list.isEmpty) return Text(l10n.admNoSessions);
        return Column(children: [
          for (final s in list)
            SessionTile(
              session: s,
              showUser: true,
              onRevoke: s.current
                  ? null
                  : () async {
                      if (!await confirmAdmin(context, title: l10n.acctSignOutSession, body: l10n.admRevokeOneBody(s.fullName ?? ''), action: l10n.acctSignOut)) {
                        return;
                      }
                      try {
                        await ref.read(adminApiProvider).revokeAccountSession(s.id);
                      } catch (e) {
                        if (context.mounted) showAdminError(context, e);
                      }
                      ref.invalidate(adminSessionsProvider);
                    },
            ),
        ]);
      }),
    );
  }
}

/// One login session: device, address, method, activity, revoke.
class SessionTile extends StatelessWidget {
  const SessionTile({super.key, required this.session, this.onRevoke, this.showUser = false});

  final SessionInfo session;
  final VoidCallback? onRevoke;
  final bool showUser;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final device = describeUserAgent(session.userAgent);
    final details = [
      authMethodLabel(l10n, session.authMethod),
      if (session.ip != null) session.ip!,
      if (session.lastUsedAt != null) l10n.admLastActive(DfFormat.relative(context, session.lastUsedAt!)),
    ].join(' · ');
    return ListTile(
      key: ValueKey('session-${session.id}'),
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        (session.userAgent ?? '').contains(RegExp('Android|iPhone|iPad|Dart')) ? Icons.phone_iphone_rounded : Icons.computer_rounded,
        color: DfColors.textSecondary,
      ),
      title: Wrap(spacing: DfSpacing.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(showUser ? (session.fullName ?? session.email ?? '') : (device.isEmpty ? l10n.acctUnknownDevice : device), style: text.titleSmall),
        if (session.current) AdminBadge(label: l10n.acctThisSession, color: DfColors.primary),
        if (session.mfa) AdminBadge(label: l10n.adm2faOn, color: DfColors.accentTeal),
      ]),
      subtitle: Text(showUser && device.isNotEmpty ? '$device · $details' : details, style: text.bodySmall),
      trailing: onRevoke == null
          ? null
          : TextButton(key: ValueKey('revoke-${session.id}'), onPressed: onRevoke, child: Text(l10n.acctSignOut)),
    );
  }
}
