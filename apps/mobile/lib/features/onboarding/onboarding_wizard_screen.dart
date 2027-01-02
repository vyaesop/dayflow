import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets/df_button.dart';
import '../auth/signup_flow_state.dart';

/// Persona answers, in display order. The keys are what `completeSignup`
/// sends to the server; [_optionLabel] gives the localized text.
const _useForOptions = ['work', 'personal', 'school'];

const _manageOptions = [
  'more_workflows',
  'construction',
  'operations',
  'product_management',
  'hr_recruiting',
];

const _workOptions = [
  'task_management',
  'business_operations',
  'client_projects',
  'content_calendar',
  'event_management',
  'digital_asset_management',
  'requests_and_approvals',
  'resource_management',
  'portfolio_management',
  'goals_and_strategy',
];

const _blank = '________';

String _optionLabel(AppLocalizations l10n, String? key) => switch (key) {
      'work' => l10n.onboardingUseForWork,
      'personal' => l10n.onboardingUseForPersonal,
      'school' => l10n.onboardingUseForSchool,
      'more_workflows' => l10n.onboardingManageMoreWorkflows,
      'construction' => l10n.onboardingManageConstruction,
      'operations' => l10n.onboardingManageOperations,
      'product_management' => l10n.onboardingManageProductManagement,
      'hr_recruiting' => l10n.onboardingManageHrRecruiting,
      'task_management' => l10n.onboardingWorkTaskManagement,
      'business_operations' => l10n.onboardingWorkBusinessOperations,
      'client_projects' => l10n.onboardingWorkClientProjects,
      'content_calendar' => l10n.onboardingWorkContentCalendar,
      'event_management' => l10n.onboardingWorkEventManagement,
      'digital_asset_management' => l10n.onboardingWorkDigitalAssetManagement,
      'requests_and_approvals' => l10n.onboardingWorkRequestsAndApprovals,
      'resource_management' => l10n.onboardingWorkResourceManagement,
      'portfolio_management' => l10n.onboardingWorkPortfolioManagement,
      'goals_and_strategy' => l10n.onboardingWorkGoalsAndStrategy,
      _ => _blank,
    };

/// Renders a localized sentence whose `{slot}` placeholder gets its own style,
/// so translators can move the blank anywhere in the sentence.
List<TextSpan> _sentenceWithSlot(
  String Function(String slot) message,
  String slotText, {
  TextStyle? style,
  TextStyle? slotStyle,
}) {
  const marker = '\u0000';
  final parts = message(marker).split(marker);
  return [
    for (var i = 0; i < parts.length; i++) ...[
      if (parts[i].isNotEmpty) TextSpan(text: parts[i], style: style),
      if (i < parts.length - 1) TextSpan(text: slotText, style: slotStyle),
    ],
  ];
}

/// Three persona questions with animated transitions; the last step creates
/// the account server-side and signs the user in.
class OnboardingWizardScreen extends ConsumerStatefulWidget {
  const OnboardingWizardScreen({super.key});

  @override
  ConsumerState<OnboardingWizardScreen> createState() => _OnboardingWizardScreenState();
}

class _OnboardingWizardScreenState extends ConsumerState<OnboardingWizardScreen> {
  int _step = 0;
  bool _creating = false;

  Future<void> _createAccount() async {
    final flow = ref.read(signupFlowProvider);
    setState(() => _creating = true);
    try {
      final me = await ref.read(authRepositoryProvider).completeSignup(
            signupToken: flow.signupToken!,
            fullName: flow.fullName,
            password: flow.password,
            useFor: flow.useFor,
            manageCategory: flow.manageCategory,
            workCategory: flow.workCategory,
          );
      ref.read(signupFlowProvider.notifier).reset();
      ref.read(authControllerProvider.notifier).signedIn(me, isFirstRun: true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _creating = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  void _selectAndAdvance(void Function(SignupFlowNotifier) apply) {
    apply(ref.read(signupFlowProvider.notifier));
    if (_step < 2) {
      setState(() => _step += 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(signupFlowProvider);
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final blankStyle = text.headlineSmall?.copyWith(color: DfColors.textTertiary);

    final (Widget title, List<String> options, String? selectedKey) = switch (_step) {
      0 => (
          Text.rich(
            TextSpan(
              children: _sentenceWithSlot(l10n.onboardingHereFor, _blank,
                  style: text.headlineSmall, slotStyle: blankStyle),
            ),
            textAlign: TextAlign.center,
          ),
          _useForOptions,
          flow.useFor,
        ),
      1 => (
          Text.rich(
            TextSpan(
              children: _sentenceWithSlot(l10n.onboardingWantToManage, _blank,
                  style: text.headlineSmall, slotStyle: blankStyle),
            ),
            textAlign: TextAlign.center,
          ),
          _manageOptions,
          flow.manageCategory,
        ),
      _ => (
          Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: l10n.onboardingWantToManage(_optionLabel(l10n, flow.manageCategory)),
                  style: text.headlineSmall?.copyWith(decoration: TextDecoration.underline)),
              TextSpan(text: '\n', style: text.headlineSmall),
              ..._sentenceWithSlot(
                l10n.onboardingMainlyWorkOn,
                flow.workCategory == null ? _blank : _optionLabel(l10n, flow.workCategory),
                style: text.headlineSmall,
                slotStyle: flow.workCategory == null
                    ? blankStyle
                    : text.headlineSmall?.copyWith(decoration: TextDecoration.underline),
              ),
            ]),
            textAlign: TextAlign.center,
          ),
          _workOptions,
          flow.workCategory,
        ),
    };

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () {
          if (_step > 0) {
            setState(() => _step -= 1);
          } else {
            context.pop();
          }
        }),
        title: SizedBox(
          width: 160,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: (_step + 2) / 4),
              duration: const Duration(milliseconds: 300),
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 4,
                backgroundColor: DfColors.primarySubtle,
                color: DfColors.primary,
              ),
            ),
          ),
        ),
        actions: [
          if (_step == 0)
            TextButton(
              onPressed: _creating ? null : _createAccount,
              child: Text(l10n.commonSkip),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(animation),
                  child: child,
                ),
              ),
              child: ListView(
                key: ValueKey(_step),
                padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xl, vertical: DfSpacing.md),
                children: [
                  title,
                  const SizedBox(height: DfSpacing.xl),
                  for (final option in options) ...[
                    _OptionCard(
                      label: _optionLabel(l10n, option),
                      selected: selectedKey == option,
                      onTap: _creating
                          ? null
                          : () => _selectAndAdvance((n) => n.update((s) => switch (_step) {
                                0 => s.copyWith(useFor: option),
                                1 => s.copyWith(manageCategory: option),
                                _ => s.copyWith(workCategory: option),
                              })),
                    ),
                    const SizedBox(height: DfSpacing.sm),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(DfSpacing.xl, 0, DfSpacing.xl, DfSpacing.md),
            child: Column(children: [
              Text(
                l10n.onboardingTermsNotice,
                textAlign: TextAlign.center,
                style: text.labelSmall,
              ),
              Wrap(alignment: WrapAlignment.center, children: [
                TextButton(onPressed: () => context.push('/legal/terms'), child: Text(l10n.legalTerms)),
                TextButton(onPressed: () => context.push('/legal/privacy'), child: Text(l10n.legalPrivacy)),
              ]),
              if (_step == 2) ...[
                const SizedBox(height: DfSpacing.sm),
                DfButton(
                  label: l10n.onboardingCreateAccount,
                  loading: _creating,
                  onPressed: flow.workCategory != null ? _createAccount : null,
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: selected
            ? (isDark ? DfColors.primary.withValues(alpha: 0.22) : DfColors.primarySubtle)
            : (isDark ? DfColors.surfaceDark : DfColors.surface),
        borderRadius: BorderRadius.circular(DfRadius.md),
        border: Border.all(
          color: selected ? DfColors.primary : (isDark ? DfColors.borderDark : DfColors.border),
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DfRadius.md),
          child: Container(
            height: 54,
            alignment: Alignment.center,
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: selected ? DfColors.primary : null,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}
