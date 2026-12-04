import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../../ui/widgets/df_text_field.dart';
import '../members/members_screen.dart';
import 'admin_api.dart';
import 'admin_common.dart';

final adminSsoProvider = FutureProvider.autoDispose<SsoConfig>((ref) => ref.watch(adminApiProvider).sso());
final adminScimProvider = FutureProvider.autoDispose<ScimStatus>((ref) => ref.watch(adminApiProvider).scim());

/// SSO connection (OIDC / SAML wizard), domain verification, JIT
/// provisioning and enforcement, and the SCIM token.
class AdminSsoSection extends ConsumerWidget {
  const AdminSsoSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sso = ref.watch(adminSsoProvider);
    return adminAsync(context, sso, retry: () => ref.invalidate(adminSsoProvider), data: (config) {
      return ListView(
        key: const ValueKey('admin-sso'),
        padding: const EdgeInsets.all(DfSpacing.md),
        children: [
          _ConnectionCard(config: config),
          _DomainsCard(config: config),
          if (config.configured) _OptionsCard(config: config),
          const _ScimCard(),
        ],
      );
    });
  }
}

Future<void> _saveSso(BuildContext context, WidgetRef ref, Map<String, dynamic> body) async {
  try {
    await ref.read(adminApiProvider).saveSso(body);
    if (context.mounted) showDfToast(context, context.l10n.commonSaved);
  } catch (e) {
    if (context.mounted) showAdminError(context, e);
  }
  ref.invalidate(adminSsoProvider);
}

// ------------------------------------------------------------------ connection

class _ConnectionCard extends ConsumerWidget {
  const _ConnectionCard({required this.config});

  final SsoConfig config;

  Future<void> _openWizard(BuildContext context) => showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final compact = DfWindowSize.of(dialogContext).isCompact;
          final wizard = SsoSetupWizard(config: config);
          return compact
              ? Dialog.fullscreen(child: wizard)
              : Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680, maxHeight: 760), child: wizard));
        },
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final protocol = config.protocol == 'saml' ? 'SAML 2.0' : 'OpenID Connect';
    return AdminCard(
      key: const ValueKey('sso-connection'),
      title: l10n.admSsoConnection,
      subtitle: l10n.admSsoConnectionBlurb,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (config.configured)
          Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(protocol, style: text.titleSmall),
            AdminBadge(
              label: config.enabled ? l10n.admSsoEnabled : l10n.admSsoDisabled,
              color: config.enabled ? DfColors.success : DfColors.textSecondary,
            ),
            if (config.enforce) AdminBadge(label: l10n.admSsoEnforced, color: DfColors.statusAmber),
            if (config.protocol == 'oidc' && config.oidcIssuer != null) Text(config.oidcIssuer!, style: text.bodySmall),
            if (config.protocol == 'saml' && config.samlIdpEntityId != null) Text(config.samlIdpEntityId!, style: text.bodySmall),
          ])
        else
          Text(l10n.admSsoNotConfigured, style: text.bodySmall),
        const SizedBox(height: DfSpacing.sm),
        Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.xs, children: [
          DfButton(
            key: const ValueKey('sso-setup'),
            label: config.configured ? l10n.admSsoEdit : l10n.admSsoSetUp,
            expand: false,
            height: 40,
            onPressed: () => _openWizard(context),
          ),
          if (config.configured)
            DfButton(
              key: const ValueKey('sso-remove'),
              label: l10n.admSsoRemove,
              variant: DfButtonVariant.outline,
              expand: false,
              height: 40,
              onPressed: () async {
                if (!await confirmAdmin(context, title: l10n.admSsoRemove, body: l10n.admSsoRemoveBody, action: l10n.commonRemove)) return;
                try {
                  await ref.read(adminApiProvider).deleteSso();
                } catch (e) {
                  if (context.mounted) showAdminError(context, e);
                }
                ref.invalidate(adminSsoProvider);
              },
            ),
        ]),
      ]),
    );
  }
}

enum _SamlSource { url, xml, manual }

/// Step-by-step OIDC or SAML setup: protocol → what to give the IdP
/// (copyable callback / SP metadata) → the IdP's details → review and save.
class SsoSetupWizard extends ConsumerStatefulWidget {
  const SsoSetupWizard({super.key, required this.config});

  final SsoConfig config;

  @override
  ConsumerState<SsoSetupWizard> createState() => _SsoSetupWizardState();
}

class _SsoSetupWizardState extends ConsumerState<SsoSetupWizard> {
  int _step = 0;
  late String _protocol = widget.config.protocol ?? 'oidc';
  late final _issuer = TextEditingController(text: widget.config.oidcIssuer ?? '');
  late final _clientId = TextEditingController(text: widget.config.oidcClientId ?? '');
  final _clientSecret = TextEditingController();
  late final _scopes = TextEditingController(text: widget.config.oidcScopes ?? 'openid email profile');
  late _SamlSource _samlSource = widget.config.samlMetadataUrl != null || !widget.config.configured ? _SamlSource.url : _SamlSource.manual;
  late final _metadataUrl = TextEditingController(text: widget.config.samlMetadataUrl ?? '');
  final _metadataXml = TextEditingController();
  late final _entityId = TextEditingController(text: widget.config.samlIdpEntityId ?? '');
  late final _ssoUrl = TextEditingController(text: widget.config.samlSsoUrl ?? '');
  final _certificate = TextEditingController();
  late bool _enable = widget.config.configured ? widget.config.enabled : true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_issuer, _clientId, _clientSecret, _scopes, _metadataUrl, _metadataXml, _entityId, _ssoUrl, _certificate]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _detailsComplete {
    if (_protocol == 'oidc') {
      return _issuer.text.trim().isNotEmpty &&
          _clientId.text.trim().isNotEmpty &&
          (_clientSecret.text.isNotEmpty || widget.config.oidcHasClientSecret);
    }
    return switch (_samlSource) {
      _SamlSource.url => _metadataUrl.text.trim().startsWith('http'),
      _SamlSource.xml => _metadataXml.text.trim().isNotEmpty,
      _SamlSource.manual => _entityId.text.trim().isNotEmpty &&
          _ssoUrl.text.trim().isNotEmpty &&
          (_certificate.text.trim().isNotEmpty || widget.config.samlCertificates.isNotEmpty),
    };
  }

  Map<String, dynamic> _body() => {
        'protocol': _protocol,
        'enabled': _enable,
        if (_protocol == 'oidc') ...{
          'oidcIssuer': _issuer.text.trim(),
          'oidcClientId': _clientId.text.trim(),
          if (_clientSecret.text.isNotEmpty) 'oidcClientSecret': _clientSecret.text,
          'oidcScopes': _scopes.text.trim().isEmpty ? 'openid email profile' : _scopes.text.trim(),
        } else
          ...switch (_samlSource) {
            _SamlSource.url => {'samlMetadataUrl': _metadataUrl.text.trim()},
            _SamlSource.xml => {'samlMetadataXml': _metadataXml.text.trim()},
            _SamlSource.manual => {
                'samlIdpEntityId': _entityId.text.trim(),
                'samlSsoUrl': _ssoUrl.text.trim(),
                if (_certificate.text.trim().isNotEmpty) 'samlCertificates': [_certificate.text.trim()],
              },
          },
      };

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(adminApiProvider).saveSso(_body());
      ref.invalidate(adminSsoProvider);
      if (!mounted) return;
      Navigator.pop(context);
      showDfToast(context, context.l10n.admSsoSaved);
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(TextEditingController c, String label, {String? hint, bool obscure = false, int maxLines = 1, Key? key}) => Padding(
        padding: const EdgeInsets.only(bottom: DfSpacing.sm),
        child: maxLines == 1
            ? DfTextField(key: key, controller: c, label: label, hint: hint, obscure: obscure, onChanged: (_) => setState(() {}))
            : TextField(
                key: key,
                controller: c,
                maxLines: maxLines,
                minLines: 3,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: InputDecoration(labelText: label, hintText: hint, alignLabelWithHint: true),
                onChanged: (_) => setState(() {}),
              ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final c = widget.config;
    final steps = <Step>[
      Step(
        title: Text(l10n.admSsoStepProtocol),
        isActive: _step >= 0,
        state: _step > 0 ? StepState.complete : StepState.indexed,
        content: RadioGroup<String>(
          groupValue: _protocol,
          onChanged: (v) => setState(() => _protocol = v ?? _protocol),
          child: Column(children: [
            RadioListTile<String>(
              key: const ValueKey('sso-protocol-oidc'),
              value: 'oidc',
              title: const Text('OpenID Connect'),
              subtitle: Text(l10n.admSsoOidcBlurb),
            ),
            RadioListTile<String>(
              key: const ValueKey('sso-protocol-saml'),
              value: 'saml',
              title: const Text('SAML 2.0'),
              subtitle: Text(l10n.admSsoSamlBlurb),
            ),
          ]),
        ),
      ),
      Step(
        title: Text(l10n.admSsoStepIdp),
        isActive: _step >= 1,
        state: _step > 1 ? StepState.complete : StepState.indexed,
        content: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_protocol == 'oidc' ? l10n.admSsoIdpOidcIntro : l10n.admSsoIdpSamlIntro, style: text.bodySmall),
          const SizedBox(height: DfSpacing.sm),
          if (_protocol == 'oidc') ...[
            CopyField(key: const ValueKey('copy-redirect-uri'), label: l10n.admSsoRedirectUri, value: c.oidcRedirectUri ?? ''),
            CopyField(label: l10n.admSsoScopes, value: 'openid email profile'),
          ] else ...[
            CopyField(key: const ValueKey('copy-sp-entity'), label: l10n.admSsoSpEntityId, value: c.samlSpEntityId ?? ''),
            CopyField(key: const ValueKey('copy-acs'), label: l10n.admSsoAcsUrl, value: c.samlAcsUrl ?? ''),
            CopyField(key: const ValueKey('copy-sp-metadata'), label: l10n.admSsoSpMetadataUrl, value: c.samlSpMetadataUrl ?? ''),
            Text(l10n.admSsoSamlAttributes, style: text.bodySmall),
          ],
        ]),
      ),
      Step(
        title: Text(l10n.admSsoStepDetails),
        isActive: _step >= 2,
        state: _step > 2 ? StepState.complete : StepState.indexed,
        content: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_protocol == 'oidc') ...[
            _field(_issuer, l10n.admSsoIssuer, hint: 'https://login.example.gov/realms/staff', key: const ValueKey('sso-issuer')),
            _field(_clientId, l10n.admSsoClientId, key: const ValueKey('sso-client-id')),
            _field(_clientSecret, l10n.admSsoClientSecret,
                hint: c.oidcHasClientSecret ? l10n.admSsoSecretKeep : null, obscure: true, key: const ValueKey('sso-client-secret')),
            _field(_scopes, l10n.admSsoScopes),
            Text(l10n.admSsoOidcDiscoveryNote, style: text.bodySmall),
          ] else ...[
            SegmentedButton<_SamlSource>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: _SamlSource.url, label: Text(l10n.admSsoMetadataUrl)),
                ButtonSegment(value: _SamlSource.xml, label: Text(l10n.admSsoMetadataXml)),
                ButtonSegment(value: _SamlSource.manual, label: Text(l10n.admSsoManual)),
              ],
              selected: {_samlSource},
              onSelectionChanged: (s) => setState(() => _samlSource = s.first),
            ),
            const SizedBox(height: DfSpacing.sm),
            switch (_samlSource) {
              _SamlSource.url => _field(_metadataUrl, l10n.admSsoMetadataUrl, hint: 'https://idp.example.gov/metadata.xml', key: const ValueKey('sso-metadata-url')),
              _SamlSource.xml => _field(_metadataXml, l10n.admSsoMetadataXml, maxLines: 8, key: const ValueKey('sso-metadata-xml')),
              _SamlSource.manual => Column(children: [
                  _field(_entityId, l10n.admSsoIdpEntityId),
                  _field(_ssoUrl, l10n.admSsoIdpSsoUrl),
                  _field(_certificate, l10n.admSsoCertificate, hint: '-----BEGIN CERTIFICATE-----', maxLines: 6),
                ]),
            },
            for (final cert in c.samlCertificates)
              Text(l10n.admSsoCertInfo(cert.subject, cert.notAfter == null ? '—' : DfFormat.date(context, cert.notAfter!)), style: text.bodySmall),
          ],
        ]),
      ),
      Step(
        title: Text(l10n.admSsoStepReview),
        isActive: _step >= 3,
        content: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.admSsoReviewNote, style: text.bodySmall),
          CheckboxListTile(
            key: const ValueKey('sso-enable'),
            contentPadding: EdgeInsets.zero,
            value: _enable,
            title: Text(l10n.admSsoEnableNow),
            subtitle: Text(l10n.admSsoEnableNowBlurb),
            onChanged: (v) => setState(() => _enable = v ?? false),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: DfSpacing.xs),
              child: Text(_error!, key: const ValueKey('sso-error'), style: text.bodySmall?.copyWith(color: DfColors.danger)),
            ),
        ]),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(c.configured ? l10n.admSsoEdit : l10n.admSsoSetUp),
        leading: IconButton(icon: const Icon(Icons.close_rounded), tooltip: l10n.commonClose, onPressed: () => Navigator.pop(context)),
      ),
      body: Stepper(
        key: const ValueKey('sso-wizard'),
        currentStep: _step,
        onStepTapped: (i) => setState(() => _step = i <= _step || _detailsComplete ? i : _step),
        controlsBuilder: (context, details) => Padding(
          padding: const EdgeInsets.only(top: DfSpacing.sm),
          child: Row(children: [
            DfButton(
              key: ValueKey('sso-next-${details.stepIndex}'),
              label: details.stepIndex == 3 ? l10n.commonSave : l10n.admNext,
              expand: false,
              height: 40,
              loading: _saving && details.stepIndex == 3,
              onPressed: details.stepIndex == 2 && !_detailsComplete ? null : details.onStepContinue,
            ),
            if (details.stepIndex > 0)
              TextButton(onPressed: details.onStepCancel, child: Text(l10n.admBack)),
          ]),
        ),
        onStepContinue: () => _step == 3 ? _save() : setState(() => _step++),
        onStepCancel: () => setState(() => _step = (_step - 1).clamp(0, 3)),
        steps: steps,
      ),
    );
  }
}

// --------------------------------------------------------------------- domains

class _DomainsCard extends ConsumerStatefulWidget {
  const _DomainsCard({required this.config});

  final SsoConfig config;

  @override
  ConsumerState<_DomainsCard> createState() => _DomainsCardState();
}

class _DomainsCardState extends ConsumerState<_DomainsCard> {
  final _domain = TextEditingController();
  final _busy = <String>{};

  @override
  void dispose() {
    _domain.dispose();
    super.dispose();
  }

  Future<void> _run(String key, Future<void> Function(AdminApi api) action, {String? success}) async {
    setState(() => _busy.add(key));
    try {
      await action(ref.read(adminApiProvider));
      if (success != null && mounted) showDfToast(context, success);
    } catch (e) {
      if (mounted) showAdminError(context, e);
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
    ref.invalidate(adminSsoProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return AdminCard(
      key: const ValueKey('sso-domains'),
      title: l10n.admSsoDomains,
      subtitle: l10n.admSsoDomainsBlurb,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final d in widget.config.domains)
          Padding(
            key: ValueKey('domain-${d.domain}'),
            padding: const EdgeInsets.only(bottom: DfSpacing.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(d.domain, style: text.titleSmall)),
                AdminBadge(
                  label: d.verified ? l10n.admSsoVerified : l10n.admSsoPending,
                  color: d.verified ? DfColors.success : DfColors.statusAmber,
                ),
                IconButton(
                  tooltip: l10n.commonRemove,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  onPressed: () async {
                    if (!await confirmAdmin(context, title: l10n.admSsoRemoveDomain(d.domain), body: l10n.admSsoRemoveDomainBody, action: l10n.commonRemove)) {
                      return;
                    }
                    await _run('rm-${d.id}', (api) => api.removeDomain(d.id));
                  },
                ),
              ]),
              if (!d.verified) ...[
                Text(l10n.admSsoTxtInstructions, style: text.bodySmall),
                const SizedBox(height: DfSpacing.xxs),
                CopyField(key: ValueKey('txt-name-${d.domain}'), label: l10n.admSsoTxtName, value: d.txtRecordName),
                CopyField(key: ValueKey('txt-value-${d.domain}'), label: l10n.admSsoTxtValue, value: d.txtRecordValue),
                Row(children: [
                  DfButton(
                    key: ValueKey('verify-${d.domain}'),
                    label: l10n.admSsoVerify,
                    expand: false,
                    height: 36,
                    loading: _busy.contains('verify-${d.id}'),
                    onPressed: () => _run('verify-${d.id}', (api) => api.verifyDomain(d.id), success: l10n.admSsoDomainVerified(d.domain)),
                  ),
                  const SizedBox(width: DfSpacing.sm),
                  if (d.lastCheckedAt != null)
                    Expanded(child: Text(l10n.admSsoLastChecked(DfFormat.relative(context, d.lastCheckedAt!)), style: text.labelSmall)),
                ]),
              ],
            ]),
          ),
        Row(children: [
          Expanded(
            child: TextField(
              key: const ValueKey('domain-input'),
              controller: _domain,
              decoration: InputDecoration(hintText: 'agency.gov', isDense: true, labelText: l10n.admSsoAddDomain),
              onSubmitted: (_) => _add(),
            ),
          ),
          const SizedBox(width: DfSpacing.xs),
          TextButton(key: const ValueKey('domain-add'), onPressed: _add, child: Text(l10n.admAdd)),
        ]),
      ]),
    );
  }

  Future<void> _add() async {
    final domain = _domain.text.trim().toLowerCase();
    if (domain.isEmpty) return;
    await _run('add', (api) => api.addDomain(domain));
    _domain.clear();
  }
}

// --------------------------------------------------------------------- options

class _OptionsCard extends ConsumerWidget {
  const _OptionsCard({required this.config});

  final SsoConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final base = {'protocol': config.protocol ?? 'oidc'};
    final canEnforce = config.enabled && config.hasVerifiedDomain;
    return AdminCard(
      key: const ValueKey('sso-options'),
      title: l10n.admSsoOptions,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SwitchListTile(
          key: const ValueKey('sso-enabled'),
          contentPadding: EdgeInsets.zero,
          value: config.enabled,
          title: Text(l10n.admSsoEnableNow),
          subtitle: Text(l10n.admSsoEnableNowBlurb),
          onChanged: (v) => _saveSso(context, ref, {...base, 'enabled': v}),
        ),
        SwitchListTile(
          key: const ValueKey('sso-jit'),
          contentPadding: EdgeInsets.zero,
          value: config.jitProvisioning,
          title: Text(l10n.admSsoJit),
          subtitle: Text(l10n.admSsoJitBlurb),
          onChanged: (v) => _saveSso(context, ref, {...base, 'jitProvisioning': v}),
        ),
        Row(children: [
          Expanded(child: Text(l10n.admSsoDefaultRole, style: text.bodyMedium)),
          DropdownButton<String>(
            key: const ValueKey('sso-default-role'),
            value: config.defaultRole,
            items: [
              for (final r in const ['member', 'viewer', 'guest']) DropdownMenuItem(value: r, child: Text(memberRoleLabel(l10n, r))),
            ],
            onChanged: (v) => v == null ? null : _saveSso(context, ref, {...base, 'defaultRole': v}),
          ),
        ]),
        const Divider(),
        SwitchListTile(
          key: const ValueKey('sso-enforce'),
          contentPadding: EdgeInsets.zero,
          value: config.enforce,
          title: Text(l10n.admSsoEnforce),
          subtitle: Text(canEnforce || config.enforce ? l10n.admSsoEnforceBlurb : l10n.admSsoEnforceNeeds),
          onChanged: !canEnforce && !config.enforce
              ? null
              : (v) async {
                  if (v && !await _confirmEnforce(context)) return;
                  if (context.mounted) await _saveSso(context, ref, {...base, 'enforce': v});
                },
        ),
        Container(
          key: const ValueKey('break-glass'),
          padding: const EdgeInsets.all(DfSpacing.sm),
          decoration: BoxDecoration(color: DfColors.statusAmber.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(DfRadius.sm)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.emergency_outlined, size: 18, color: DfColors.statusAmber),
            const SizedBox(width: DfSpacing.xs),
            Expanded(child: Text(l10n.admSsoBreakGlass, style: text.bodySmall)),
          ]),
        ),
      ]),
    );
  }

  Future<bool> _confirmEnforce(BuildContext context) async {
    final l10n = context.l10n;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('enforce-confirm'),
        icon: const Icon(Icons.warning_amber_rounded, color: DfColors.statusAmber),
        title: Text(l10n.admSsoEnforceConfirmTitle),
        content: SizedBox(
          width: 440,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.admSsoEnforceConfirmBody),
            const SizedBox(height: DfSpacing.sm),
            Text(l10n.admSsoBreakGlass, style: Theme.of(dialogContext).textTheme.bodySmall),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
          TextButton(key: const ValueKey('enforce-confirm-yes'), onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.admSsoEnforce)),
        ],
      ),
    );
    return result ?? false;
  }
}

// ------------------------------------------------------------------------ SCIM

class _ScimCard extends ConsumerWidget {
  const _ScimCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final scim = ref.watch(adminScimProvider);
    return AdminCard(
      key: const ValueKey('scim'),
      title: l10n.admScim,
      subtitle: l10n.admScimBlurb,
      child: adminAsync(context, scim, retry: () => ref.invalidate(adminScimProvider), data: (s) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CopyField(key: const ValueKey('scim-base-url'), label: l10n.admScimBaseUrl, value: s.baseUrl),
          if (s.active)
            Text(
              l10n.admScimActive(s.hint ?? '', s.lastUsedAt == null ? l10n.admNeverUsed : DfFormat.relative(context, s.lastUsedAt!)),
              style: text.bodySmall,
            )
          else
            Text(l10n.admScimNone, style: text.bodySmall),
          const SizedBox(height: DfSpacing.sm),
          Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.xs, children: [
            DfButton(
              key: const ValueKey('scim-rotate'),
              label: s.active ? l10n.admScimRotate : l10n.admScimCreate,
              expand: false,
              height: 40,
              onPressed: () async {
                if (s.active && !await confirmAdmin(context, title: l10n.admScimRotate, body: l10n.admScimRotateBody, action: l10n.admScimRotate)) return;
                try {
                  final result = await ref.read(adminApiProvider).rotateScim();
                  if (context.mounted) await showSecretOnce(context, title: l10n.admScimTokenTitle, secret: result.token);
                } catch (e) {
                  if (context.mounted) showAdminError(context, e);
                }
                ref.invalidate(adminScimProvider);
              },
            ),
            if (s.active)
              DfButton(
                key: const ValueKey('scim-revoke'),
                label: l10n.admRevoke,
                variant: DfButtonVariant.outline,
                expand: false,
                height: 40,
                onPressed: () async {
                  if (!await confirmAdmin(context, title: l10n.admScimRevokeTitle, body: l10n.admScimRevokeBody, action: l10n.admRevoke)) return;
                  try {
                    await ref.read(adminApiProvider).revokeScim();
                  } catch (e) {
                    if (context.mounted) showAdminError(context, e);
                  }
                  ref.invalidate(adminScimProvider);
                },
              ),
          ]),
        ]);
      }),
    );
  }
}
