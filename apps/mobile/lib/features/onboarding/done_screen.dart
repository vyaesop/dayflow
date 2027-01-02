import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';

/// Confetti finale after signup, then into the app.
class OnboardingDoneScreen extends ConsumerStatefulWidget {
  const OnboardingDoneScreen({super.key});

  @override
  ConsumerState<OnboardingDoneScreen> createState() => _OnboardingDoneScreenState();
}

class _OnboardingDoneScreenState extends ConsumerState<OnboardingDoneScreen> {
  late final ConfettiController _confetti =
      ConfettiController(duration: const Duration(seconds: 2))..play();

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  void _finish() {
    ref.read(authControllerProvider.notifier).completeFirstRun();
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return Scaffold(
      body: Stack(children: [
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xl),
            child: Column(children: [
              const Spacer(flex: 2),
              Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(color: DfColors.success, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 56),
              ),
              const SizedBox(height: DfSpacing.xl),
              Text(l10n.onboardingDoneTitle, style: text.displaySmall),
              const SizedBox(height: DfSpacing.xs),
              Text(
                l10n.onboardingDoneSubtitle(context.term.workspace.one, context.term.workspace.oneCap),
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: DfColors.textSecondary),
              ),
              const Spacer(flex: 3),
              DfButton(label: l10n.onboardingStartExploring, onPressed: _finish),
              const SizedBox(height: DfSpacing.xl),
            ]),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirection: math.pi / 2,
            emissionFrequency: 0.28,
            numberOfParticles: 14,
            maxBlastForce: 24,
            minBlastForce: 8,
            gravity: 0.25,
            colors: const [
              DfColors.primary,
              DfColors.accentGreen,
              DfColors.accentAmber,
              DfColors.accentPink,
              DfColors.accentBlue,
            ],
          ),
        ),
      ]),
    );
  }
}
