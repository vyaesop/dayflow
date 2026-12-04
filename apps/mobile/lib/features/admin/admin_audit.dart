import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_date_picker.dart';
import 'admin_api.dart';
import 'admin_common.dart';
import 'admin_members.dart';

/// Action prefixes offered in the filter (docs/api/security.md, "Actions").
const auditActionPresets = ['auth.*', 'session.*', 'member.*', 'security.*', 'sso.*', 'scim.*', 'api_token.*', 'export.*', 'account.*'];

/// The security audit log: filter by actor, action prefix and date range
/// (picked in the user's calendar), keyset-paged, expandable metadata, CSV export.
class AdminAuditSection extends ConsumerStatefulWidget {
  const AdminAuditSection({super.key});

  @override
  ConsumerState<AdminAuditSection> createState() => _AdminAuditSectionState();
}

class _AdminAuditSectionState extends ConsumerState<AdminAuditSection> {
  AuditFilter _filter = const AuditFilter();
  final _action = TextEditingController();
  final _entries = <AuditEntry>[];
  int? _nextCursor;
  bool _loading = false;
  bool _exporting = false;
  int _resets = 0;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _action.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _entries.clear();
        _nextCursor = null;
      }
    });
    final filter = _filter;
    try {
      final page = await ref.read(adminApiProvider).audit(filter, cursor: reset ? null : _nextCursor);
      if (!mounted || filter != _filter) return;
      setState(() {
        _entries.addAll(page.entries);
        _nextCursor = page.nextCursor;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setFilter(AuditFilter next) {
    if (next == _filter) return;
    setState(() => _filter = next);
    _loading = false;
    _load(reset: true);
  }

  Future<void> _pickDate({required bool from}) async {
    final now = DateTime.now();
    final current = from ? _filter.from : _filter.to;
    final picked = await showDfDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      helpText: from ? context.l10n.admAuditFrom : context.l10n.admAuditTo,
    );
    if (picked == null) return;
    _setFilter(from ? _filter.copyWith(from: () => picked) : _filter.copyWith(to: () => picked));
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final csv = await ref.read(adminApiProvider).auditCsv(_filter);
      if (!mounted) return;
      final day = DateTime.now().toIso8601String().substring(0, 10);
      await saveAdminFile(context, ref, 'audit-log-$day.csv', utf8.encode(csv), isText: true);
    } catch (e) {
      if (mounted) showAdminError(context, e);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final members = ref.watch(adminDirectoryProvider).valueOrNull?.members ?? const <AdminMember>[];
    final names = {for (final m in members) m.userId: m.fullName};

    return ListView(
      key: const ValueKey('admin-audit'),
      padding: const EdgeInsets.all(DfSpacing.md),
      children: [
        Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            key: ValueKey('audit-actor-box-$_resets'),
            width: 220,
            child: DropdownButtonFormField<String?>(
              key: const ValueKey('audit-actor'),
              initialValue: _filter.actorUserId,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.admAuditActor, isDense: true),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(l10n.admAuditAnyone)),
                for (final m in members) DropdownMenuItem<String?>(value: m.userId, child: Text(m.fullName, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => _setFilter(_filter.copyWith(actorUserId: () => v)),
            ),
          ),
          SizedBox(
            width: 220,
            child: TextField(
              key: const ValueKey('audit-action'),
              controller: _action,
              decoration: InputDecoration(
                labelText: l10n.admAuditAction,
                hintText: 'auth.*',
                isDense: true,
                suffixIcon: PopupMenuButton<String>(
                  key: const ValueKey('audit-action-presets'),
                  tooltip: l10n.admAuditPresets,
                  icon: const Icon(Icons.arrow_drop_down_rounded),
                  onSelected: (v) {
                    _action.text = v;
                    _setFilter(_filter.copyWith(action: () => v));
                  },
                  itemBuilder: (_) => [for (final p in auditActionPresets) PopupMenuItem(value: p, child: Text(p))],
                ),
              ),
              onSubmitted: (v) => _setFilter(_filter.copyWith(action: () => v.trim().isEmpty ? null : v.trim())),
            ),
          ),
          OutlinedButton.icon(
            key: const ValueKey('audit-from'),
            icon: const Icon(Icons.event_rounded, size: 18),
            label: Text(_filter.from == null ? l10n.admAuditFrom : '${l10n.admAuditFrom}: ${DfFormat.date(context, _filter.from!)}'),
            onPressed: () => _pickDate(from: true),
          ),
          OutlinedButton.icon(
            key: const ValueKey('audit-to'),
            icon: const Icon(Icons.event_rounded, size: 18),
            label: Text(_filter.to == null ? l10n.admAuditTo : '${l10n.admAuditTo}: ${DfFormat.date(context, _filter.to!)}'),
            onPressed: () => _pickDate(from: false),
          ),
          if (!_filter.isEmpty)
            TextButton(
              key: const ValueKey('audit-clear'),
              onPressed: () {
                _action.clear();
                _resets++;
                _setFilter(const AuditFilter());
              },
              child: Text(l10n.admClearFilters),
            ),
          DfButton(
            key: const ValueKey('audit-export'),
            label: l10n.admExportCsv,
            variant: DfButtonVariant.tonal,
            expand: false,
            height: 40,
            loading: _exporting,
            icon: const Icon(Icons.download_rounded, size: 18),
            onPressed: _export,
          ),
        ]),
        const SizedBox(height: DfSpacing.sm),
        if (_error != null && _entries.isEmpty)
          AdminErrorView(error: _error!, onRetry: () => _load(reset: true))
        else if (!_loading && _entries.isEmpty)
          Padding(padding: const EdgeInsets.all(DfSpacing.lg), child: Text(l10n.admAuditEmpty, textAlign: TextAlign.center, style: text.bodySmall))
        else
          for (final e in _entries) _AuditTile(entry: e, actorName: e.actorUserId == null ? null : names[e.actorUserId]),
        if (_loading)
          const Padding(padding: EdgeInsets.all(DfSpacing.md), child: Center(child: CircularProgressIndicator()))
        else if (_nextCursor != null)
          Center(
            child: TextButton(key: const ValueKey('audit-more'), onPressed: _load, child: Text(l10n.admLoadMore)),
          ),
      ],
    );
  }
}

class _AuditTile extends StatelessWidget {
  const _AuditTile({required this.entry, this.actorName});

  final AuditEntry entry;
  final String? actorName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final actor = switch (entry.actorType) {
      'token' => l10n.admActorToken(actorName ?? entry.actorUserId ?? ''),
      'scim' => l10n.admActorScim,
      'system' => l10n.admActorSystem,
      _ => actorName ?? entry.actorUserId ?? l10n.admActorUnknown,
    };
    final icon = switch (entry.actorType) {
      'token' => Icons.key_rounded,
      'scim' => Icons.sync_alt_rounded,
      'system' => Icons.settings_suggest_outlined,
      _ => Icons.person_outline_rounded,
    };
    final failed = entry.action.contains('failed') || entry.action.contains('reuse');
    Widget line(String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '$label: ', style: text.labelSmall),
              TextSpan(text: value, style: text.bodySmall),
            ])),
          );
    return Card(
      key: ValueKey('audit-${entry.id}'),
      margin: const EdgeInsets.only(bottom: DfSpacing.xs),
      child: ExpansionTile(
        leading: Icon(icon, color: failed ? DfColors.danger : DfColors.textSecondary),
        title: Text(entry.action, style: text.titleSmall?.copyWith(fontFamily: 'monospace')),
        subtitle: Text('$actor · ${adminDateTime(context, entry.createdAt)}', style: text.bodySmall),
        childrenPadding: const EdgeInsets.fromLTRB(DfSpacing.md, 0, DfSpacing.md, DfSpacing.sm),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          line(l10n.admAuditTarget, entry.targetType == null ? null : '${entry.targetType} ${entry.targetId ?? ''}'),
          line(l10n.admAuditIp, entry.ip),
          line(l10n.admAuditDevice, entry.userAgent),
          line(l10n.admAuditRequest, entry.requestId),
          if (entry.metadata.isNotEmpty)
            Container(
              key: ValueKey('audit-meta-${entry.id}'),
              width: double.infinity,
              margin: const EdgeInsets.only(top: DfSpacing.xs),
              padding: const EdgeInsets.all(DfSpacing.sm),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
                borderRadius: BorderRadius.circular(DfRadius.sm),
              ),
              child: SelectableText(
                const JsonEncoder.withIndent('  ').convert(entry.metadata),
                style: text.bodySmall?.copyWith(fontFamily: 'monospace'),
              ),
            ),
        ],
      ),
    );
  }
}
