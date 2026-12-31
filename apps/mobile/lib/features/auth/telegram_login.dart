import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/auth/auth_repository.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_text_field.dart';
import '../account_security/login_steps.dart';
import '../account_security/security_api.dart';
import '../admin/admin_common.dart';
import 'signup_flow_state.dart';

/// Where Telegram's sign-in comes back to: the app's scheme on devices, this
/// web app (which routes in the URL fragment) on the web.
String telegramReturnUrl() => kIsWeb ? '${Uri.base.origin}/#/telegram/callback' : 'dayflow:///telegram/callback';

/// Whether the server offers Telegram; the button is hidden until it says so.
final telegramAvailableProvider = FutureProvider<bool>((ref) => ref.watch(authRepositoryProvider).telegramAvailable());

final telegramVerifierStoreProvider =
    Provider<SsoVerifierStore>((ref) => const SsoVerifierStore('telegram_code_verifier'));

/// "Continue with Telegram" and the divider above the email field.
class TelegramLoginSection extends ConsumerStatefulWidget {
  const TelegramLoginSection({super.key});

  @override
  ConsumerState<TelegramLoginSection> createState() => _TelegramLoginSectionState();
}

class _TelegramLoginSectionState extends ConsumerState<TelegramLoginSection> {
  bool _busy = false;
  bool _opened = false;
  String? _error;

  Future<void> _continue() async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _opened = false;
      _error = null;
    });
    try {
      final pkce = newPkce();
      final url = await ref
          .read(authRepositoryProvider)
          .telegramStart(returnTo: telegramReturnUrl(), clientChallenge: pkce.challenge);
      await ref.read(telegramVerifierStoreProvider).save(pkce.verifier);
      final opened = await ref.read(ssoLauncherProvider)(url);
      if (mounted) setState(() => opened ? _opened = true : _error = l10n.loginSsoBrowserFailed);
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(telegramAvailableProvider).valueOrNull != true) return const SizedBox.shrink();
    final l10n = context.l10n;
    final small = Theme.of(context).textTheme.bodySmall;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DfButton(
        key: const ValueKey('auth-telegram'),
        label: l10n.authContinueWithTelegram,
        icon: const Icon(Icons.telegram, size: 24),
        loading: _busy,
        onPressed: _continue,
      ),
      if (_opened || _error != null) ...[
        const SizedBox(height: DfSpacing.sm),
        Text(
          _error ?? l10n.authTelegramOpened,
          key: const ValueKey('auth-telegram-note'),
          textAlign: TextAlign.center,
          style: _error == null ? small : small?.copyWith(color: DfColors.danger),
        ),
      ],
      const SizedBox(height: DfSpacing.xl),
      Row(children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
          child: Text(l10n.authOr, style: small),
        ),
        const Expanded(child: Divider()),
      ]),
      const SizedBox(height: DfSpacing.xl),
    ]);
  }
}

/// Lands Telegram's redirect: exchanges the one-time code, then signs in,
/// offers the account picker, or asks for the email address to link.
class TelegramCallbackScreen extends ConsumerStatefulWidget {
  const TelegramCallbackScreen({super.key, required this.params});

  final Map<String, String> params;

  @override
  ConsumerState<TelegramCallbackScreen> createState() => _TelegramCallbackScreenState();
}

class _TelegramCallbackScreenState extends ConsumerState<TelegramCallbackScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _exchange());
  }

  Future<void> _exchange() async {
    final l10n = context.l10n;
    final repo = ref.read(authRepositoryProvider);
    final auth = ref.read(authControllerProvider.notifier);
    final code = widget.params['code'];
    try {
      await auth.restored();
      // Already signed in: the router leaves this screen by itself.
      if (!mounted || ref.read(authControllerProvider) is SignedIn) return;
      final verifier = await ref.read(telegramVerifierStoreProvider).take();
      if (!mounted) return;
      if (code == null || verifier == null) {
        final cancelled = widget.params['error'] == 'access_denied';
        setState(() => _error = cancelled ? '' : (widget.params['error_description'] ?? l10n.loginSsoErrExpired));
        return;
      }
      final result = await repo.telegramExchange(code, verifier);
      if (!mounted) return;
      final flow = ref.read(signupFlowProvider.notifier);
      flow.start(email: '', isSignup: false);
      switch (result) {
        case TelegramNeedsEmail(:final linkToken, :final fullName):
          flow.update((s) => s.copyWith(telegramToken: linkToken, fullName: fullName));
          context.go('/auth/telegram-email');
        case TelegramKnownUser(:final selectToken, :final accounts):
          flow.update((s) => s.copyWith(selectToken: selectToken, accounts: accounts));
          if (accounts.length == 1) {
            auth.signedIn(await repo.selectAccount(selectToken: selectToken, accountId: accounts.first.id));
          } else {
            context.go('/auth/accounts');
          }
      }
    } catch (e) {
      if (!mounted || handleLoginGate(context, ref, e)) return;
      setState(() => _error = adminErrorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final error = _error;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: DfMaxWidth(
            maxWidth: DfBreakpoints.formMaxWidth,
            child: Padding(
              padding: const EdgeInsets.all(DfSpacing.xl),
              child: error == null
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: DfSpacing.md),
                      Text(l10n.loginSsoSigningIn, style: text.bodyMedium),
                    ])
                  : Column(key: const ValueKey('telegram-callback-error'), mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.error_outline_rounded, color: DfColors.danger, size: 36),
                      const SizedBox(height: DfSpacing.sm),
                      Text(l10n.loginSsoFailed, style: text.titleMedium),
                      if (error.isNotEmpty) ...[
                        const SizedBox(height: DfSpacing.xs),
                        Text(error, textAlign: TextAlign.center, style: text.bodySmall),
                      ],
                      const SizedBox(height: DfSpacing.md),
                      DfButton(
                        label: l10n.loginSsoTryAgain,
                        expand: false,
                        onPressed: () => context.go('/auth/email?mode=login'),
                      ),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// First Telegram sign-in: the email address to link, confirmed by a code on
/// the next screen. Works for new people and for existing email users.
class TelegramEmailScreen extends ConsumerStatefulWidget {
  const TelegramEmailScreen({super.key});

  @override
  ConsumerState<TelegramEmailScreen> createState() => _TelegramEmailScreenState();
}

class _TelegramEmailScreenState extends ConsumerState<TelegramEmailScreen> {
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  bool get _valid => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(_email.text.trim());

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final email = _email.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(authRepositoryProvider).requestOtp(email, signup: false);
      ref.read(signupFlowProvider.notifier).update((s) => s.copyWith(email: email, devCode: result.devCode));
      if (mounted) context.push('/auth/otp');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(leading: BackButton(onPressed: () => context.go('/welcome'))),
      body: SafeArea(
        child: DfMaxWidth(
          maxWidth: DfBreakpoints.formMaxWidth,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xl, vertical: DfSpacing.md),
            children: [
              Text(l10n.authTelegramEmailTitle, textAlign: TextAlign.center, style: text.headlineSmall),
              const SizedBox(height: DfSpacing.xs),
              Text(l10n.authTelegramEmailBlurb, textAlign: TextAlign.center, style: text.bodySmall),
              const SizedBox(height: DfSpacing.xl),
              DfTextField(
                key: const ValueKey('telegram-email'),
                controller: _email,
                label: l10n.authEmailLabel,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autofocus: true,
                errorText: _error,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _valid && !_busy ? _continue() : null,
              ),
              const SizedBox(height: DfSpacing.md),
              DfButton(
                key: const ValueKey('telegram-email-continue'),
                label: l10n.authContinueWithEmail,
                loading: _busy,
                onPressed: _valid ? _continue : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
