import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../core/api/api_errors.dart';
import '../../l10n/l10n.dart';

/// One change of a status column (`GET /items/:id/status-history`).
class StatusChange {
  const StatusChange({required this.id, required this.columnId, this.fromLabelId, this.toLabelId, required this.at, this.actorName});

  final String id;
  final String columnId;
  final String? fromLabelId;
  final String? toLabelId;
  final DateTime at;

  /// Null when an automation or an import made the change.
  final String? actorName;

  factory StatusChange.fromJson(Map<String, dynamic> json) => StatusChange(
    id: '${json['id']}',
    columnId: json['columnId'] as String,
    fromLabelId: json['fromLabelId'] as String?,
    toLabelId: json['toLabelId'] as String?,
    at: DateTime.parse(json['at'] as String).toLocal(),
    actorName: (json['actor'] as Map<String, dynamic>?)?['fullName'] as String?,
  );
}

/// Newest first.
final statusHistoryProvider = FutureProvider.autoDispose.family<List<StatusChange>, String>(
  (ref, itemId) async => [
    for (final c in await ApiClient.instance.getList('/items/$itemId/status-history')) StatusChange.fromJson(c as Map<String, dynamic>),
  ],
);

/// How long each change lasted: until the next newer change of the same
/// column, or [now] for the current status.
Map<String, Duration> statusDurations(List<StatusChange> newestFirst, DateTime now) {
  final until = <String, DateTime>{};
  final result = <String, Duration>{};
  for (final change in newestFirst) {
    result[change.id] = (until[change.columnId] ?? now).difference(change.at);
    until[change.columnId] = change.at;
  }
  return result;
}

Future<void> showStatusHistory(BuildContext context, {required String itemId, required List<BoardColumn> columns}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => StatusHistorySheet(itemId: itemId, columns: columns),
    );

class StatusHistorySheet extends ConsumerWidget {
  const StatusHistorySheet({super.key, required this.itemId, required this.columns});

  final String itemId;
  final List<BoardColumn> columns;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final byId = {for (final c in columns) c.id: c};

    Widget label(StatusChange change, String? labelId) {
      final found = byId[change.columnId]?.statusLabels.where((l) => l.id == labelId).firstOrNull;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 10, color: DfColors.token(found?.color ?? 'grey')),
          const SizedBox(width: DfSpacing.xxs),
          Flexible(
            child: Text(
              found?.label ?? (labelId == null ? l10n.commonNone : l10n.statusHistoryRemovedLabel),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, 0, DfSpacing.md, DfSpacing.lg),
        children: [
          Text(l10n.statusHistoryTitle, style: text.titleMedium),
          const SizedBox(height: DfSpacing.sm),
          ...ref
              .watch(statusHistoryProvider(itemId))
              .when(
                loading: () => const [Center(child: CircularProgressIndicator())],
                error: (e, _) => [Text(context.apiErrorText(e))],
                data: (changes) {
                  if (changes.isEmpty) return [Text(l10n.statusHistoryEmpty, style: text.bodySmall)];
                  final lasted = statusDurations(changes, DateTime.now());
                  final severalColumns = changes.map((c) => c.columnId).toSet().length > 1;
                  return [
                    for (final c in changes)
                      ListTile(
                        key: ValueKey('status-change-${c.id}'),
                        contentPadding: EdgeInsets.zero,
                        title: Wrap(
                          spacing: DfSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            label(c, c.fromLabelId),
                            const Icon(Icons.arrow_forward_rounded, size: 14, color: DfColors.textTertiary),
                            label(c, c.toLabelId),
                          ],
                        ),
                        subtitle: Text(
                          [
                            if (severalColumns) byId[c.columnId]?.title ?? '',
                            DfFormat.dateTime(context, c.at),
                            c.actorName ?? l10n.statusHistoryAutomatic,
                          ].where((s) => s.isNotEmpty).join(' · '),
                        ),
                        trailing: Text(_duration(l10n, lasted[c.id]!), style: text.labelMedium),
                      ),
                  ];
                },
              ),
        ],
      ),
    );
  }

  static String _duration(AppLocalizations l10n, Duration d) => d.inDays > 0
      ? l10n.statusHistoryDays(d.inDays)
      : d.inHours > 0
      ? l10n.statusHistoryHours(d.inHours)
      : l10n.statusHistoryMinutes(d.inMinutes < 0 ? 0 : d.inMinutes);
}
