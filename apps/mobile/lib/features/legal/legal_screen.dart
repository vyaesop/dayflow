import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/layout/adaptive.dart';

/// Terms of Use or Privacy Policy. The text is a plain-language draft that
/// describes what the app does; it needs a lawyer's review, the operator's
/// details and translations before a public launch, and says so on screen.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.document});

  /// `terms` or `privacy`.
  final String document;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final privacy = document == 'privacy';
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/splash')),
        title: Text(privacy ? l10n.legalPrivacy : l10n.legalTerms),
      ),
      body: DfMaxWidth(
        child: SelectionArea(
          child: ListView(padding: const EdgeInsets.all(DfSpacing.md), children: [
            Container(
              padding: const EdgeInsets.all(DfSpacing.sm),
              decoration: BoxDecoration(
                color: DfColors.accentAmber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(DfRadius.sm),
              ),
              child: Text(l10n.legalDraftNotice, style: text.bodySmall),
            ),
            for (final (heading, body) in privacy ? _privacy : _terms) ...[
              const SizedBox(height: DfSpacing.lg),
              Text(heading, style: text.titleMedium),
              const SizedBox(height: DfSpacing.xxs),
              Text(body, style: text.bodyMedium),
            ],
          ]),
        ),
      ),
    );
  }
}

const _terms = [
  (
    'Using Dayflow',
    'Dayflow is a tool for planning and tracking work with other people. You need an account, and you must give an email address you control. You are responsible for what happens under your account, so keep your sign-in details to yourself.',
  ),
  (
    'Your content',
    'What you and your team put into Dayflow stays yours. You allow the service to store, copy and display it only as needed to run Dayflow for you and the people you share it with.',
  ),
  (
    'Organisation accounts',
    'If you join an organisation, its administrators control that space. They can see and export its content, change what you can access, and remove you from it.',
  ),
  (
    'Fair use',
    'Do not use Dayflow to break the law, to harm or harass people, to spread malware, to send spam, or to get into accounts or data that are not yours. Accounts that do this can be suspended.',
  ),
  (
    'Availability',
    'Dayflow is offered as it is, without a promise that it will always be available or free of faults. Keep your own copy of anything you cannot afford to lose; boards can be exported at any time.',
  ),
  (
    'Ending your use',
    'You can stop using Dayflow and delete your account in Settings at any time.',
  ),
];

const _privacy = [
  (
    'What we store',
    'Your name, email address and, if you add one, a profile picture. A scrambled form of your password, never the password itself. If you sign in with Telegram, the identifier Telegram gives us. The content you and your team create, including comments and files.',
  ),
  (
    'What we record for security',
    'When you sign in or change important settings, we record the time, the network address and the type of device. Organisation administrators can see these records for their own organisation.',
  ),
  (
    'What we use it for',
    'To run Dayflow: to sign you in, show your work to the people you share it with, send the emails and notifications you have turned on, and keep accounts safe. We do not sell your data and do not show advertising.',
  ),
  (
    'Who else is involved',
    'Other companies help run the service: hosting and database, file storage, and email delivery. Telegram is involved only if you sign in with it, Google Firebase only if push notifications are turned on, and a map provider only when you open a map.',
  ),
  (
    'On your device',
    'Dayflow keeps a copy of recent work on your device so it can be used without a connection. It is removed when you sign out.',
  ),
  (
    'Your choices',
    'You can correct your details and turn off emails and notifications in Settings, export boards, and delete your account. Deletion takes effect after a waiting period shown in Settings, during which you can change your mind.',
  ),
];
