import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_text_field.dart';
import '../admin/admin_common.dart';
import '../auth/signup_flow_state.dart';
import 'security_api.dart';
import 'two_factor_widgets.dart';

/// The second-factor step a login is waiting on.
class TwoFactorChallenge {
  const TwoFactorChallenge({required this.challengeToken, required this.setup});

  final String challengeToken;

  /// The organisation requires 2FA and the user has none: enrol first.
  final bool setup;
}

final twoFactorChallengeProvider = StateProvider<TwoFactorChallenge?>((ref) => null);

/// Why the login was sent to SSO (`sso_required`), for the SSO screen's banner.
final ssoRequiredProvider = StateProvider<bool>((ref) => false);

/// Routes a refused session creation (docs/api/security.md: `sso_required`,
/// `2fa_required`, `2fa_setup_required`) to the matching step. Returns
/// whether it handled the error.
bool handleLoginGate(BuildContext context, WidgetRef ref, Object error) {
  if (error is! ApiException) return false;
  final code = apiErrorCode(error);
  final token = error.data?['challengeToken'] as String?;
  switch (code) {
    case 'sso_required':
      ref.read(ssoRequiredProvider.notifier).state = true;
      context.push('/auth/sso');
      return true;
    case '2fa_required' || '2fa_setup_required' when token != null:
      ref.read(twoFactorChallengeProvider.notifier).state =
          TwoFactorChallenge(challengeToken: token, setup: code == '2fa_setup_required');
      context.push('/auth/2fa');
      return true;
  }
  return false;
}

// ======================================================================= 2FA

/// The 2FA challenge (TOTP or recovery code) and setup-during-login.
class TwoFactorLoginScreen extends ConsumerStatefulWidget {
  const TwoFactorLoginScreen({super.key});

  @override
  ConsumerState<TwoFactorLoginScreen> createState() => _TwoFactorLoginScreenState();
}

class _TwoFactorLoginScreenState extends ConsumerState<TwoFactorLoginScreen> {
  final _code = TextEditingController();
  bool _useRecovery = false;
  bool _busy = false;
  String? _error;
  TotpEnrollment? _enrollment;
  List<String>? _recoveryCodes;
  Map<String, dynamic>? _pendingSession;

  @override
  void initState() {
    super.initState();
    final challenge = ref.read(twoFactorChallengeProvider);
    if (challenge?.setup == true) _loadSetup(challenge!.challengeToken);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _loadSetup(String token) async {
    try {
      final e = await ref.read(accountSecurityApiProvider).loginSetup(token);
      if (mounted) setState(() => _enrollment = e);
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    }
  }

  Future<void> _submit(String code) async {
    final challenge = ref.read(twoFactorChallengeProvider);
    if (challenge == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(accountSecurityApiProvider).loginVerify(challenge.challengeToken, code);
      if (!mounted) return;
      switch (result) {
        case TwoFactorLoginSession(:final session, :final recoveryCodes):
          if (recoveryCodes.isNotEmpty) {
            setState(() {
              _recoveryCodes = recoveryCodes;
              _pendingSession = session;
            });
          } else {
            await _finish(session);
          }
        case TwoFactorLoginChoose(:final selectToken, :final accounts):
          ref.read(signupFlowProvider.notifier).update(
                (s) => s.copyWith(selectToken: selectToken, accounts: accounts.map(AccountSummary.fromJson).toList()),
              );
          context.pushReplacement('/auth/accounts');
      }
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish(Map<String, dynamic> session) async {
    final me = await ref.read(authRepositoryProvider).adoptSession(session);
    ref.read(twoFactorChallengeProvider.notifier).state = null;
    ref.read(authControllerProvider.notifier).signedIn(me);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final challenge = ref.watch(twoFactorChallengeProvider);
    final setup = challenge?.setup ?? false;
    Widget body;
    if (challenge == null) {
      body = Text(l10n.acct2faExpired, textAlign: TextAlign.center);
    } else if (_recoveryCodes != null) {
      body = RecoveryCodesView(codes: _recoveryCodes!, onDone: () => _finish(_pendingSession!));
    } else if (setup) {
      body = _enrollment == null
          ? (_error == null ? const Center(child: CircularProgressIndicator()) : Text(_error!, style: const TextStyle(color: DfColors.danger)))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l10n.acct2faRequiredByOrg, style: text.bodySmall),
              const SizedBox(height: DfSpacing.sm),
              TotpEnrollPanel(enrollment: _enrollment!, onSubmit: _submit, error: _error, busy: _busy),
            ]);
    } else {
      final valid = _useRecovery ? RegExp(r'^\w{5}-?\w{5}$').hasMatch(_code.text.trim()) : RegExp(r'^\d{6}$').hasMatch(_code.text.trim());
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_useRecovery ? l10n.acct2faEnterRecovery : l10n.acct2faEnterCode, textAlign: TextAlign.center, style: text.bodyMedium),
        const SizedBox(height: DfSpacing.md),
        DfTextField(
          key: const ValueKey('login-2fa-code'),
          controller: _code,
          label: _useRecovery ? l10n.acctRecoveryCodeLabel : l10n.acct2faCodeLabel,
          keyboardType: _useRecovery ? TextInputType.text : TextInputType.number,
          autofocus: true,
          autofillHints: const [AutofillHints.oneTimeCode],
          errorText: _error,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => valid ? _submit(_code.text.trim()) : null,
        ),
        const SizedBox(height: DfSpacing.md),
        DfButton(key: const ValueKey('login-2fa-verify'), label: l10n.acct2faVerify, loading: _busy, onPressed: valid ? () => _submit(_code.text.trim()) : null),
        TextButton(
          key: const ValueKey('login-2fa-toggle'),
          onPressed: () => setState(() {
            _useRecovery = !_useRecovery;
            _code.clear();
            _error = null;
          }),
          child: Text(_useRecovery ? l10n.acct2faUseApp : l10n.acct2faUseRecovery),
        ),
      ]);
    }
    return Scaffold(
      appBar: AppBar(leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/welcome'))),
      body: SafeArea(
        child: DfMaxWidth(
          maxWidth: DfBreakpoints.formMaxWidth,
          child: ListView(
            key: const ValueKey('login-2fa'),
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xl, vertical: DfSpacing.md),
            children: [
              Text(setup ? l10n.acct2faSetupTitle : l10n.acct2faTitle, textAlign: TextAlign.center, style: text.headlineSmall),
              const SizedBox(height: DfSpacing.lg),
              body,
            ],
          ),
        ),
      ),
    );
  }
}

// ======================================================================= SSO

/// "Continue with your organisation": email → IdP in the browser → back to
/// `dayflow://sso/callback` (devices) or `/sso/callback` (web).
class SsoLoginScreen extends ConsumerStatefulWidget {
  const SsoLoginScreen({super.key});

  @override
  ConsumerState<SsoLoginScreen> createState() => _SsoLoginScreenState();
}

class _SsoLoginScreenState extends ConsumerState<SsoLoginScreen> {
  late final _email = TextEditingController(text: ref.read(signupFlowProvider).email);
  bool _busy = false;
  String? _error;
  bool _noSso = false;
  String? _redirectedTo;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  bool get _valid => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(_email.text.trim());

  Future<void> _continue() async {
    final l10n = context.l10n;
    final email = _email.text.trim();
    setState(() {
      _busy = true;
      _error = null;
      _noSso = false;
    });
    try {
      final pkce = newPkce();
      final start = await ref.read(accountSecurityApiProvider).ssoStart(email, returnTo: ssoReturnUrl(), clientChallenge: pkce.challenge);
      if (!mounted) return;
      if (!start.sso || start.redirectUrl == null) {
        setState(() => _noSso = true);
        return;
      }
      await ref.read(ssoVerifierStoreProvider).save(pkce.verifier);
      final opened = await ref.read(ssoLauncherProvider)(Uri.parse(start.redirectUrl!));
      if (!mounted) return;
      setState(() => opened ? _redirectedTo = start.accountName : _error = l10n.loginSsoBrowserFailed);
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final required = ref.watch(ssoRequiredProvider);
    return Scaffold(
      appBar: AppBar(leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/welcome'))),
      body: SafeArea(
        child: DfMaxWidth(
          maxWidth: DfBreakpoints.formMaxWidth,
          child: ListView(
            key: const ValueKey('login-sso'),
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xl, vertical: DfSpacing.md),
            children: [
              Text(l10n.loginSsoTitle, textAlign: TextAlign.center, style: text.headlineSmall),
              const SizedBox(height: DfSpacing.xs),
              Text(required ? l10n.loginSsoRequired : l10n.loginSsoBlurb, textAlign: TextAlign.center, style: text.bodySmall),
              const SizedBox(height: DfSpacing.xl),
              DfTextField(
                key: const ValueKey('login-sso-email'),
                controller: _email,
                label: l10n.authEmailLabel,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                errorText: _error,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _valid && !_busy ? _continue() : null,
              ),
              const SizedBox(height: DfSpacing.md),
              DfButton(
                key: const ValueKey('login-sso-continue'),
                label: l10n.loginSsoContinue,
                loading: _busy,
                icon: const Icon(Icons.apartment_rounded, size: 20),
                onPressed: _valid ? _continue : null,
              ),
              if (_redirectedTo != null) ...[
                const SizedBox(height: DfSpacing.md),
                Text(l10n.loginSsoOpened(_redirectedTo!), key: const ValueKey('login-sso-opened'), textAlign: TextAlign.center, style: text.bodySmall),
              ],
              if (_noSso) ...[
                const SizedBox(height: DfSpacing.md),
                Text(l10n.loginSsoNotUsed, key: const ValueKey('login-sso-none'), textAlign: TextAlign.center, style: text.bodySmall),
                TextButton(
                  onPressed: () {
                    ref.read(signupFlowProvider.notifier).start(email: _email.text.trim(), isSignup: false);
                    context.pushReplacement('/auth/password');
                  },
                  child: Text(l10n.loginSsoUsePassword),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Lands the IdP's redirect: exchanges the one-time code (with the PKCE
/// verifier) for a session, or explains the IdP error.
class SsoCallbackScreen extends ConsumerStatefulWidget {
  const SsoCallbackScreen({super.key, required this.params});

  final Map<String, String> params;

  @override
  ConsumerState<SsoCallbackScreen> createState() => _SsoCallbackScreenState();
}

class _SsoCallbackScreenState extends ConsumerState<SsoCallbackScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _exchange());
  }

  Future<void> _exchange() async {
    final l10n = context.l10n;
    final code = widget.params['code'];
    final idpError = widget.params['error'];
    if (code == null || idpError != null) {
      setState(() => _error = ssoErrorText(l10n, idpError, widget.params['error_description']));
      return;
    }
    try {
      await ref.read(authControllerProvider.notifier).restored();
      if (!mounted) return;
      final verifier = await ref.read(ssoVerifierStoreProvider).take();
      final session = await ref.read(accountSecurityApiProvider).ssoExchange(code, verifier);
      final me = await ref.read(authRepositoryProvider).adoptSession(session);
      ref.read(ssoRequiredProvider.notifier).state = false;
      ref.read(authControllerProvider.notifier).signedIn(me);
    } catch (e) {
      if (!mounted) return;
      if (handleLoginGate(context, ref, e)) return;
      setState(() => _error = adminErrorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: DfMaxWidth(
            maxWidth: DfBreakpoints.formMaxWidth,
            child: Padding(
              padding: const EdgeInsets.all(DfSpacing.xl),
              child: _error == null
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: DfSpacing.md),
                      Text(l10n.loginSsoSigningIn, style: text.bodyMedium),
                    ])
                  : Column(key: const ValueKey('sso-callback-error'), mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.error_outline_rounded, color: DfColors.danger, size: 36),
                      const SizedBox(height: DfSpacing.sm),
                      Text(l10n.loginSsoFailed, style: text.titleMedium),
                      const SizedBox(height: DfSpacing.xs),
                      Text(_error!, textAlign: TextAlign.center, style: text.bodySmall),
                      const SizedBox(height: DfSpacing.md),
                      DfButton(label: l10n.loginSsoTryAgain, expand: false, onPressed: () => context.go('/auth/sso')),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

String ssoErrorText(AppLocalizations l10n, String? code, String? description) => switch (code) {
      'email_domain_not_allowed' => l10n.loginSsoErrDomain,
      'not_provisioned' => l10n.loginSsoErrNotProvisioned,
      'membership_inactive' => l10n.loginSsoErrInactive,
      'sso_disabled' => l10n.loginSsoErrDisabled,
      'expired' || 'invalid_state' => l10n.loginSsoErrExpired,
      _ => (description ?? '').isNotEmpty ? description! : l10n.loginSsoErrGeneric,
    };
