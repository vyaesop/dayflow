import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../../ui/widgets/df_text_field.dart';
import '../home/home_providers.dart';
import 'admin_api.dart';
import 'admin_common.dart';

final adminShowAllTokensProvider = StateProvider.autoDispose<bool>((ref) => false);
final adminTokensProvider = FutureProvider.autoDispose<List<ApiTokenInfo>>(
  (ref) => ref.watch(adminApiProvider).tokens(all: ref.watch(adminShowAllTokensProvider)),
);
final adminScopesProvider = FutureProvider.autoDispose<List<ApiScopeInfo>>((ref) => ref.watch(adminApiProvider).scopes());
final adminWebhooksProvider = FutureProvider.autoDispose<List<WebhookInfo>>((ref) => ref.watch(adminApiProvider).webhooks());
final adminEventTypesProvider = FutureProvider.autoDispose<List<String>>((ref) => ref.watch(adminApiProvider).webhookEventTypes());
final adminDeliveriesProvider =
    FutureProvider.autoDispose.family<List<WebhookDelivery>, String>((ref, id) => ref.watch(adminApiProvider).deliveries(id));

Color _statusColor(String status) => switch (status) {
      'active' || 'succeeded' => DfColors.success,
      'failed' || 'revoked' => DfColors.danger,
      'pending' => DfColors.statusAmber,
      _ => DfColors.textSecondary,
    };

// ================================================================== API tokens

/// Personal and account API tokens: create with scopes and expiry (secret
/// shown once), last use, revoke.
class AdminApiTokensSection extends ConsumerWidget {
  const AdminApiTokensSection({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final created = await showDialog<ApiTokenInfo>(context: context, builder: (_) => const _CreateTokenDialog());
    if (created == null || !context.mounted) return;
    await showSecretOnce(context, title: context.l10n.admTokenCreated(created.name), secret: created.secret ?? '');
    ref.invalidate(adminTokensProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final tokens = ref.watch(adminTokensProvider);
    final showAll = ref.watch(adminShowAllTokensProvider);
    return ListView(
      key: const ValueKey('admin-api'),
      padding: const EdgeInsets.all(DfSpacing.md),
      children: [
        Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          DfButton(
            key: const ValueKey('token-create'),
            label: l10n.admTokenCreate,
            expand: false,
            height: 40,
            icon: const Icon(Icons.add_rounded, size: 18),
            onPressed: () => _create(context, ref),
          ),
          FilterChip(
            key: const ValueKey('token-show-all'),
            label: Text(l10n.admTokenShowAll),
            selected: showAll,
            onSelected: (v) => ref.read(adminShowAllTokensProvider.notifier).state = v,
          ),
        ]),
        const SizedBox(height: DfSpacing.xs),
        Text(l10n.admTokenIntro, style: text.bodySmall),
        const SizedBox(height: DfSpacing.sm),
        adminAsync(context, tokens, retry: () => ref.invalidate(adminTokensProvider), data: (list) {
          if (list.isEmpty) return Padding(padding: const EdgeInsets.all(DfSpacing.lg), child: Text(l10n.admTokensEmpty, textAlign: TextAlign.center));
          return Column(children: [for (final t in list) _TokenTile(token: t, showOwner: showAll)]);
        }),
      ],
    );
  }
}

class _TokenTile extends ConsumerWidget {
  const _TokenTile({required this.token, required this.showOwner});

  final ApiTokenInfo token;
  final bool showOwner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final used = token.lastUsedAt == null
        ? l10n.admNeverUsed
        : l10n.admTokenLastUsed(DfFormat.relative(context, token.lastUsedAt!), token.lastUsedIp ?? '—');
    final expires = token.expiresAt == null ? l10n.admTokenNoExpiry : l10n.admTokenExpires(DfFormat.date(context, token.expiresAt!));
    return Padding(
      key: ValueKey('token-${token.id}'),
      padding: const EdgeInsets.only(bottom: DfSpacing.xs),
      child: DfCard(
        padding: const EdgeInsets.all(DfSpacing.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: DfSpacing.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(token.name, style: text.titleSmall),
                AdminBadge(label: token.kind == 'account' ? l10n.admTokenAccount : l10n.admTokenPersonal, color: DfColors.accentPurple),
                AdminBadge(label: _tokenStatus(l10n, token.status), color: _statusColor(token.status)),
              ]),
              Text(token.display, style: text.bodySmall?.copyWith(fontFamily: 'monospace')),
              if (showOwner && token.userName != null) Text(token.userName!, style: text.bodySmall),
              const SizedBox(height: DfSpacing.xxs),
              Wrap(spacing: DfSpacing.xxs, runSpacing: DfSpacing.xxs, children: [
                for (final s in token.scopes) AdminBadge(label: s, color: DfColors.accentBlue),
              ]),
              const SizedBox(height: DfSpacing.xxs),
              Text('$used · $expires', style: text.labelSmall),
            ]),
          ),
          if (token.status == 'active')
            TextButton(
              key: ValueKey('token-revoke-${token.id}'),
              onPressed: () async {
                if (!await confirmAdmin(context, title: l10n.admTokenRevokeTitle(token.name), body: l10n.admTokenRevokeBody, action: l10n.admRevoke)) {
                  return;
                }
                try {
                  await ref.read(adminApiProvider).revokeToken(token.id);
                } catch (e) {
                  if (context.mounted) showAdminError(context, e);
                }
                ref.invalidate(adminTokensProvider);
              },
              child: Text(l10n.admRevoke, style: const TextStyle(color: DfColors.danger)),
            ),
        ]),
      ),
    );
  }
}

String _tokenStatus(AppLocalizations l10n, String status) => switch (status) {
      'expired' => l10n.admTokenExpired,
      'revoked' => l10n.admTokenRevoked,
      _ => l10n.admStatusActive,
    };

class _CreateTokenDialog extends ConsumerStatefulWidget {
  const _CreateTokenDialog();

  @override
  ConsumerState<_CreateTokenDialog> createState() => _CreateTokenDialogState();
}

class _CreateTokenDialogState extends ConsumerState<_CreateTokenDialog> {
  final _name = TextEditingController();
  String _kind = 'personal';
  final _scopes = <String>{'boards:read'};
  int? _expiryDays = 90;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final created = await ref
          .read(adminApiProvider)
          .createToken(name: _name.text.trim(), scopes: _scopes.toList(), kind: _kind, expiresInDays: _expiryDays);
      if (mounted) Navigator.pop(context, created);
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final scopes = ref.watch(adminScopesProvider);
    return AlertDialog(
      key: const ValueKey('token-dialog'),
      title: Text(l10n.admTokenCreate),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DfTextField(
              key: const ValueKey('token-name'),
              controller: _name,
              label: l10n.admTokenName,
              hint: l10n.admTokenNameHint,
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: DfSpacing.sm),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'personal', label: Text(l10n.admTokenPersonal)),
                ButtonSegment(value: 'account', label: Text(l10n.admTokenAccount)),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() {
                _kind = s.first;
                if (_kind == 'personal') _scopes.remove('admin');
              }),
            ),
            const SizedBox(height: DfSpacing.xxs),
            Text(_kind == 'account' ? l10n.admTokenAccountBlurb : l10n.admTokenPersonalBlurb, style: text.bodySmall),
            const SizedBox(height: DfSpacing.sm),
            Text(l10n.admTokenScopes, style: text.labelMedium),
            adminAsync(context, scopes, retry: () => ref.invalidate(adminScopesProvider), data: (list) {
              return Column(children: [
                for (final s in list)
                  CheckboxListTile(
                    key: ValueKey('scope-${s.scope}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _scopes.contains(s.scope),
                    title: Text(s.scope, style: text.titleSmall?.copyWith(fontFamily: 'monospace')),
                    subtitle: Text(s.description, style: text.bodySmall),
                    onChanged: s.accountTokensOnly && _kind != 'account'
                        ? null
                        : (v) => setState(() => v == true ? _scopes.add(s.scope) : _scopes.remove(s.scope)),
                  ),
              ]);
            }),
            const SizedBox(height: DfSpacing.xs),
            DropdownButtonFormField<int?>(
              key: const ValueKey('token-expiry'),
              initialValue: _expiryDays,
              decoration: InputDecoration(labelText: l10n.admTokenExpiry, isDense: true),
              items: [
                for (final d in const [30, 90, 365]) DropdownMenuItem<int?>(value: d, child: Text(l10n.admDays(d))),
                DropdownMenuItem<int?>(value: null, child: Text(l10n.admTokenNoExpiry)),
              ],
              onChanged: (v) => setState(() => _expiryDays = v),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: DfSpacing.xs),
                child: Text(_error!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        TextButton(
          key: const ValueKey('token-create-save'),
          onPressed: _saving || _name.text.trim().isEmpty || _scopes.isEmpty ? null : _create,
          child: Text(l10n.admCreate),
        ),
      ],
    );
  }
}

// ==================================================================== webhooks

/// Webhooks: create (URL, events, board or account scope), signing secret
/// (shown once), delivery log with status and latency, redeliver, test, and
/// the auto-disabled state.
class AdminWebhooksSection extends ConsumerWidget {
  const AdminWebhooksSection({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final created = await showDialog<WebhookInfo>(context: context, builder: (_) => const _CreateWebhookDialog());
    if (created == null || !context.mounted) return;
    await showSecretOnce(context, title: context.l10n.admWebhookSecretTitle, secret: created.secret ?? '', note: context.l10n.admWebhookSecretNote);
    ref.invalidate(adminWebhooksProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final webhooks = ref.watch(adminWebhooksProvider);
    final boards = {
      for (final w in ref.watch(workspacesProvider).valueOrNull ?? const <WorkspaceSummary>[])
        for (final b in w.boards) b.id: b.name,
    };
    return ListView(
      key: const ValueKey('admin-webhooks'),
      padding: const EdgeInsets.all(DfSpacing.md),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: DfButton(
            key: const ValueKey('webhook-create'),
            label: l10n.admWebhookCreate,
            expand: false,
            height: 40,
            icon: const Icon(Icons.add_rounded, size: 18),
            onPressed: () => _create(context, ref),
          ),
        ),
        const SizedBox(height: DfSpacing.sm),
        adminAsync(context, webhooks, retry: () => ref.invalidate(adminWebhooksProvider), data: (list) {
          if (list.isEmpty) return Padding(padding: const EdgeInsets.all(DfSpacing.lg), child: Text(l10n.admWebhooksEmpty, textAlign: TextAlign.center));
          return Column(children: [for (final w in list) _WebhookTile(webhook: w, boardName: w.boardId == null ? null : boards[w.boardId])]);
        }),
      ],
    );
  }
}

String _disabledReason(AppLocalizations l10n, String? reason) => switch (reason) {
      'failures' => l10n.admWebhookDisabledFailures,
      'creator_inactive' => l10n.admWebhookDisabledCreator,
      _ => l10n.admWebhookDisabledManual,
    };

class _WebhookTile extends ConsumerWidget {
  const _WebhookTile({required this.webhook, this.boardName});

  final WebhookInfo webhook;
  final String? boardName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final w = webhook;
    final scope = w.scope == 'account' ? l10n.admWebhookAccountWide : l10n.admWebhookBoard(boardName ?? context.term.board.one);
    return Padding(
      key: ValueKey('webhook-${w.id}'),
      padding: const EdgeInsets.only(bottom: DfSpacing.xs),
      child: DfCard(
        padding: const EdgeInsets.all(DfSpacing.sm),
        onTap: () => showDialog<void>(context: context, builder: (_) => _WebhookDialog(webhookId: w.id, boardName: boardName)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.webhook_rounded, size: 18, color: w.enabled ? DfColors.primary : DfColors.textTertiary),
            const SizedBox(width: DfSpacing.xs),
            Expanded(child: Text(w.url, style: text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
            AdminBadge(
              label: w.enabled ? l10n.admStatusActive : l10n.admWebhookDisabled,
              color: w.enabled ? DfColors.success : (w.autoDisabled ? DfColors.danger : DfColors.textSecondary),
            ),
          ]),
          if ((w.description ?? '').isNotEmpty) Text(w.description!, style: text.bodySmall),
          Text('$scope · ${w.events.contains('*') ? l10n.admWebhookAllEvents : l10n.admWebhookEventCount(w.events.length)}', style: text.labelSmall),
          if (!w.enabled)
            Padding(
              key: ValueKey('webhook-disabled-${w.id}'),
              padding: const EdgeInsets.only(top: DfSpacing.xxs),
              child: Row(children: [
                Icon(w.autoDisabled ? Icons.error_outline_rounded : Icons.pause_circle_outline_rounded, size: 16, color: DfColors.danger),
                const SizedBox(width: DfSpacing.xxs),
                Expanded(child: Text(_disabledReason(l10n, w.disabledReason), style: text.bodySmall?.copyWith(color: DfColors.danger))),
                TextButton(
                  key: ValueKey('webhook-enable-${w.id}'),
                  onPressed: () async {
                    try {
                      await ref.read(adminApiProvider).updateWebhook(w.id, {'enabled': true});
                      if (context.mounted) showDfToast(context, l10n.admWebhookReenabled);
                    } catch (e) {
                      if (context.mounted) showAdminError(context, e);
                    }
                    ref.invalidate(adminWebhooksProvider);
                  },
                  child: Text(l10n.admWebhookReenable),
                ),
              ]),
            )
          else if (w.consecutiveFailures > 0)
            Text(l10n.admWebhookFailing(w.consecutiveFailures), style: text.bodySmall?.copyWith(color: DfColors.statusAmber)),
        ]),
      ),
    );
  }
}

class _CreateWebhookDialog extends ConsumerStatefulWidget {
  const _CreateWebhookDialog();

  @override
  ConsumerState<_CreateWebhookDialog> createState() => _CreateWebhookDialogState();
}

class _CreateWebhookDialogState extends ConsumerState<_CreateWebhookDialog> {
  final _url = TextEditingController();
  final _description = TextEditingController();
  bool _accountWide = true;
  String? _boardId;
  bool _allEvents = false;
  final _events = <String>{'item.created'};
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    _description.dispose();
    super.dispose();
  }

  bool get _valid =>
      Uri.tryParse(_url.text.trim())?.hasScheme == true && (_allEvents || _events.isNotEmpty) && (_accountWide || _boardId != null);

  Future<void> _create() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final created = await ref.read(adminApiProvider).createWebhook(
            url: _url.text.trim(),
            events: _allEvents ? const ['*'] : _events.toList(),
            boardId: _accountWide ? null : _boardId,
            description: _description.text.trim(),
          );
      if (mounted) Navigator.pop(context, created);
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final types = ref.watch(adminEventTypesProvider);
    final workspaces = ref.watch(workspacesProvider).valueOrNull ?? const <WorkspaceSummary>[];
    return AlertDialog(
      key: const ValueKey('webhook-dialog'),
      title: Text(l10n.admWebhookCreate),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DfTextField(
              key: const ValueKey('webhook-url'),
              controller: _url,
              label: l10n.admWebhookUrl,
              hint: 'https://hooks.agency.gov/dayflow',
              keyboardType: TextInputType.url,
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: DfSpacing.xxs),
            Text(l10n.admWebhookChallengeNote, style: text.bodySmall),
            const SizedBox(height: DfSpacing.sm),
            DfTextField(controller: _description, label: l10n.admWebhookDescription),
            const SizedBox(height: DfSpacing.sm),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: true, label: Text(l10n.admWebhookAccountWide)),
                ButtonSegment(value: false, label: Text(context.term.board.oneCap)),
              ],
              selected: {_accountWide},
              onSelectionChanged: (s) => setState(() => _accountWide = s.first),
            ),
            if (!_accountWide)
              DropdownButtonFormField<String>(
                key: const ValueKey('webhook-board'),
                initialValue: _boardId,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.term.board.oneCap, isDense: true),
                items: [
                  for (final w in workspaces)
                    for (final b in w.boards) DropdownMenuItem(value: b.id, child: Text('${w.name} / ${b.name}', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _boardId = v),
              ),
            const SizedBox(height: DfSpacing.sm),
            CheckboxListTile(
              key: const ValueKey('webhook-all-events'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _allEvents,
              title: Text(l10n.admWebhookAllEvents),
              onChanged: (v) => setState(() => _allEvents = v ?? false),
            ),
            if (!_allEvents)
              adminAsync(context, types, retry: () => ref.invalidate(adminEventTypesProvider), data: (list) {
                return Wrap(spacing: DfSpacing.xxs, runSpacing: DfSpacing.xxs, children: [
                  for (final e in list)
                    if (_accountWide || !e.startsWith('member.'))
                      FilterChip(
                        key: ValueKey('event-$e'),
                        label: Text(e, style: text.labelSmall),
                        selected: _events.contains(e),
                        onSelected: (v) => setState(() => v ? _events.add(e) : _events.remove(e)),
                      ),
                ]);
              }),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: DfSpacing.xs),
                child: Text(_error!, key: const ValueKey('webhook-error'), style: text.bodySmall?.copyWith(color: DfColors.danger)),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        TextButton(
          key: const ValueKey('webhook-create-save'),
          onPressed: _saving || !_valid ? null : _create,
          child: Text(l10n.admCreate),
        ),
      ],
    );
  }
}

class _WebhookDialog extends ConsumerWidget {
  const _WebhookDialog({required this.webhookId, this.boardName});

  final String webhookId;
  final String? boardName;

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function(AdminApi api) action) async {
    try {
      await action(ref.read(adminApiProvider));
    } catch (e) {
      if (context.mounted) showAdminError(context, e);
    }
    ref.invalidate(adminWebhooksProvider);
    ref.invalidate(adminDeliveriesProvider(webhookId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final webhook = ref.watch(adminWebhooksProvider).valueOrNull?.where((w) => w.id == webhookId).firstOrNull;
    final deliveries = ref.watch(adminDeliveriesProvider(webhookId));
    if (webhook == null) return const AlertDialog(content: SizedBox(height: 80, child: Center(child: CircularProgressIndicator())));
    return AlertDialog(
      key: const ValueKey('webhook-detail'),
      title: Text(webhook.url, style: text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
      content: SizedBox(
        width: 620,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SwitchListTile(
            key: const ValueKey('webhook-enabled'),
            contentPadding: EdgeInsets.zero,
            value: webhook.enabled,
            title: Text(webhook.enabled ? l10n.admStatusActive : l10n.admWebhookDisabled),
            subtitle: webhook.enabled ? null : Text(_disabledReason(l10n, webhook.disabledReason)),
            onChanged: (v) => _run(context, ref, (api) => api.updateWebhook(webhookId, {'enabled': v})),
          ),
          Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xs, children: [
            OutlinedButton.icon(
              key: const ValueKey('webhook-test'),
              icon: const Icon(Icons.send_rounded, size: 16),
              label: Text(l10n.admWebhookSendTest),
              onPressed: () => _run(context, ref, (api) async {
                final d = await api.testWebhook(webhookId);
                if (context.mounted) {
                  showDfToast(context, l10n.admWebhookTestResult(d.lastStatusCode?.toString() ?? d.status, d.lastLatencyMs ?? 0));
                }
              }),
            ),
            OutlinedButton.icon(
              key: const ValueKey('webhook-rotate'),
              icon: const Icon(Icons.autorenew_rounded, size: 16),
              label: Text(l10n.admWebhookRotate),
              onPressed: () async {
                if (!await confirmAdmin(context, title: l10n.admWebhookRotate, body: l10n.admWebhookRotateBody, action: l10n.admWebhookRotate)) return;
                if (!context.mounted) return;
                await _run(context, ref, (api) async {
                  final secret = await api.rotateWebhookSecret(webhookId);
                  if (context.mounted) await showSecretOnce(context, title: l10n.admWebhookSecretTitle, secret: secret, note: l10n.admWebhookSecretNote);
                });
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.delete_outline_rounded, size: 16, color: DfColors.danger),
              label: Text(l10n.commonDelete, style: const TextStyle(color: DfColors.danger)),
              onPressed: () async {
                if (!await confirmAdmin(context, title: l10n.admWebhookDeleteTitle, body: l10n.admWebhookDeleteBody, action: l10n.commonDelete)) return;
                if (!context.mounted) return;
                await _run(context, ref, (api) => api.deleteWebhook(webhookId));
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ]),
          const SizedBox(height: DfSpacing.sm),
          Row(children: [
            Expanded(child: Text(l10n.admWebhookDeliveries, style: text.labelMedium)),
            IconButton(
              tooltip: l10n.admRefresh,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              onPressed: () => ref.invalidate(adminDeliveriesProvider(webhookId)),
            ),
          ]),
          Flexible(
            child: adminAsync(context, deliveries, retry: () => ref.invalidate(adminDeliveriesProvider(webhookId)), data: (list) {
              if (list.isEmpty) return Text(l10n.admWebhookNoDeliveries, style: text.bodySmall);
              return ListView(shrinkWrap: true, children: [
                for (final d in list)
                  ListTile(
                    key: ValueKey('delivery-${d.id}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      switch (d.status) {
                        'succeeded' => Icons.check_circle_rounded,
                        'failed' => Icons.cancel_rounded,
                        'pending' => Icons.schedule_rounded,
                        _ => Icons.remove_circle_outline_rounded,
                      },
                      color: _statusColor(d.status),
                      size: 20,
                    ),
                    title: Text('${d.eventType}${d.isTest ? ' · ${l10n.admWebhookTest}' : ''}', style: text.titleSmall),
                    subtitle: Text(
                      [
                        if (d.lastStatusCode != null) 'HTTP ${d.lastStatusCode}',
                        if (d.lastLatencyMs != null) l10n.admLatency(d.lastLatencyMs!),
                        l10n.admAttempts(d.attempts),
                        adminDateTime(context, d.createdAt),
                        if ((d.lastError ?? '').isNotEmpty) d.lastError!,
                      ].join(' · '),
                      style: text.bodySmall,
                    ),
                    trailing: d.status == 'pending'
                        ? null
                        : TextButton(
                            key: ValueKey('redeliver-${d.id}'),
                            onPressed: () => _run(context, ref, (api) async {
                              await api.redeliver(webhookId, d.id);
                              if (context.mounted) showDfToast(context, l10n.admWebhookRedelivered);
                            }),
                            child: Text(l10n.admWebhookRedeliver),
                          ),
                  ),
              ]);
            }),
          ),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose))],
    );
  }
}
