import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets/df_button.dart';
import '../admin/admin_common.dart';
import 'security_api.dart';

/// TOTP setup: the otpauth URI as a QR code, the secret for manual entry,
/// and the first code to confirm. Used in settings and during login when the
/// organisation requires 2FA.
class TotpEnrollPanel extends StatefulWidget {
  const TotpEnrollPanel({super.key, required this.enrollment, required this.onSubmit, this.error, this.busy = false});

  final TotpEnrollment enrollment;
  final ValueChanged<String> onSubmit;
  final String? error;
  final bool busy;

  @override
  State<TotpEnrollPanel> createState() => _TotpEnrollPanelState();
}

class _TotpEnrollPanelState extends State<TotpEnrollPanel> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  bool get _valid => RegExp(r'^\d{6}$').hasMatch(_code.text.trim());

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Column(key: const ValueKey('totp-enroll'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.acct2faScan, style: text.bodyMedium),
      const SizedBox(height: DfSpacing.sm),
      Center(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(DfSpacing.xs),
          child: QrImageView(key: const ValueKey('totp-qr'), data: widget.enrollment.otpauthUri, size: 180, backgroundColor: Colors.white),
        ),
      ),
      const SizedBox(height: DfSpacing.sm),
      CopyField(key: const ValueKey('totp-secret'), label: l10n.acct2faManualKey, value: widget.enrollment.secret),
      const SizedBox(height: DfSpacing.xs),
      TextField(
        key: const ValueKey('totp-code'),
        controller: _code,
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        maxLength: 6,
        decoration: InputDecoration(labelText: l10n.acct2faCodeLabel, errorText: widget.error, counterText: ''),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _valid ? widget.onSubmit(_code.text.trim()) : null,
      ),
      const SizedBox(height: DfSpacing.sm),
      DfButton(
        key: const ValueKey('totp-confirm'),
        label: l10n.acct2faConfirm,
        loading: widget.busy,
        onPressed: _valid && !widget.busy ? () => widget.onSubmit(_code.text.trim()) : null,
      ),
    ]);
  }
}

/// One-time recovery codes: shown once, with copy and download.
class RecoveryCodesView extends ConsumerWidget {
  const RecoveryCodesView({super.key, required this.codes, required this.onDone});

  final List<String> codes;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final all = codes.join('\n');
    return Column(key: const ValueKey('recovery-codes'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Icon(Icons.warning_amber_rounded, color: DfColors.statusAmber, size: 20),
        const SizedBox(width: DfSpacing.xs),
        Expanded(child: Text(l10n.acctRecoveryIntro, style: text.bodySmall)),
      ]),
      const SizedBox(height: DfSpacing.sm),
      Wrap(spacing: DfSpacing.md, runSpacing: DfSpacing.xs, children: [
        for (final c in codes) SelectableText(c, style: text.titleSmall?.copyWith(fontFamily: 'monospace')),
      ]),
      const SizedBox(height: DfSpacing.sm),
      Wrap(spacing: DfSpacing.sm, children: [
        OutlinedButton.icon(
          key: const ValueKey('recovery-copy'),
          icon: const Icon(Icons.copy_rounded, size: 16),
          label: Text(l10n.commonCopy),
          onPressed: () => copyToClipboard(context, all),
        ),
        OutlinedButton.icon(
          key: const ValueKey('recovery-download'),
          icon: const Icon(Icons.download_rounded, size: 16),
          label: Text(l10n.admDownload),
          onPressed: () => saveAdminFile(context, ref, 'dayflow-recovery-codes.txt', utf8.encode('$all\n'), isText: true),
        ),
      ]),
      const SizedBox(height: DfSpacing.sm),
      DfButton(key: const ValueKey('recovery-done'), label: l10n.acctRecoverySaved, onPressed: onDone),
    ]);
  }
}
