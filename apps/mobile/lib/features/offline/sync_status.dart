import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/offline/connectivity_monitor.dart';
import '../../core/offline/outbox.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';

/// Offline UI (docs/architecture/offline.md): the banner over every
/// signed-in page, the sync indicator in the desktop top bar, the per-row
/// pending mark and the Pending changes sheet.
///
/// Widgets take the outbox and connectivity monitor as optional parameters
/// (the app-wide singletons by default) so tests can drive them directly.

/// "Offline — showing saved data, last synced 14:05", or the count of
/// queued / failed writes; tapping opens [showPendingChangesSheet]. Renders
/// nothing while online with an empty queue.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, this.outbox, this.connectivity});

  final Outbox? outbox;
  final ConnectivityMonitor? connectivity;

  @override
  Widget build(BuildContext context) {
    final box = outbox ?? Outbox.instance;
    final link = connectivity ?? ConnectivityMonitor.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([box, link.online, link.lastSyncedAt]),
      builder: (context, _) {
        final l10n = context.l10n;
        final online = link.online.value;
        final failed = box.failedCount;
        final pending = box.pendingCount;
        if (online && failed == 0 && pending == 0) return const SizedBox.shrink();

        final last = link.lastSyncedAt.value;
        final String message;
        final IconData icon;
        final Color background;
        if (!online) {
          message = last == null ? l10n.offlineBanner : l10n.offlineBannerSince(formatSyncTime(context, last));
          icon = Icons.cloud_off_rounded;
          background = DfColors.textSecondary;
        } else if (failed > 0) {
          message = l10n.syncFailedCount(failed);
          icon = Icons.error_outline_rounded;
          background = DfColors.danger;
        } else {
          message = l10n.syncPendingCount(pending);
          icon = Icons.cloud_upload_outlined;
          background = DfColors.primary;
        }
        final extra = !online && (pending > 0 || failed > 0)
            ? ' · ${failed > 0 ? l10n.syncFailedCount(failed) : l10n.syncPendingCount(pending)}'
            : '';

        return Material(
          key: const ValueKey('offline-banner'),
          color: background,
          child: SafeArea(
            bottom: false,
            child: InkWell(
              onTap: () => showPendingChangesSheet(context, outbox: box, connectivity: link),
              child: Semantics(
                liveRegion: true,
                button: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
                  child: Row(children: [
                    Icon(icon, size: 16, color: Colors.white),
                    const SizedBox(width: DfSpacing.xs),
                    Expanded(
                      child: Text(
                        '$message$extra',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white),
                      ),
                    ),
                    if (pending > 0 || failed > 0)
                      Text(
                        l10n.syncStatusReview,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                              decorationColor: Colors.white,
                            ),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "14:05" today, "Mar 4, 14:05" otherwise — in the user's locale.
String formatSyncTime(BuildContext context, DateTime at) {
  final now = DateTime.now();
  final sameDay = now.year == at.year && now.month == at.month && now.day == at.day;
  final time = DateFormat.Hm(context.localeTag).format(at);
  return sameDay ? time : '${DateFormat.MMMd(context.localeTag).format(at)}, $time';
}

/// Cloud icon for the top bar: synced, syncing, pending, offline or failed.
class SyncStatusButton extends StatelessWidget {
  const SyncStatusButton({super.key, this.outbox, this.connectivity});

  final Outbox? outbox;
  final ConnectivityMonitor? connectivity;

  @override
  Widget build(BuildContext context) {
    final box = outbox ?? Outbox.instance;
    final link = connectivity ?? ConnectivityMonitor.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([box, link.online]),
      builder: (context, _) {
        final l10n = context.l10n;
        final (IconData icon, Color? color, String tooltip) = switch ((link.online.value, box.failedCount, box.pendingCount)) {
          (_, final failed, _) when failed > 0 => (Icons.cloud_off_outlined, DfColors.danger, l10n.syncFailedCount(failed)),
          (false, _, _) => (Icons.cloud_off_rounded, DfColors.textSecondary, l10n.syncStatusOffline),
          (true, _, final pending) when pending > 0 =>
            (Icons.cloud_sync_outlined, DfColors.primary, box.isSyncing ? l10n.syncStatusSyncing : l10n.syncPendingCount(pending)),
          _ => (Icons.cloud_done_outlined, null, l10n.syncStatusSynced),
        };
        final count = box.pendingCount + box.failedCount;
        return IconButton(
          key: const ValueKey('sync-status'),
          tooltip: tooltip,
          onPressed: () => showPendingChangesSheet(context, outbox: box, connectivity: link),
          icon: Badge(
            isLabelVisible: count > 0,
            label: Text('$count'),
            child: Icon(icon, color: color),
          ),
        );
      },
    );
  }
}

/// Small cloud next to an item that has queued (or failed) writes.
class PendingSyncMark extends StatelessWidget {
  const PendingSyncMark({super.key, required this.itemId, this.outbox});

  final String itemId;
  final Outbox? outbox;

  @override
  Widget build(BuildContext context) {
    final box = outbox ?? Outbox.instance;
    return ListenableBuilder(
      listenable: box,
      builder: (context, _) {
        final failed = box.failedItemIds.contains(itemId);
        if (!failed && !box.pendingItemIds.contains(itemId)) return const SizedBox.shrink();
        final l10n = context.l10n;
        return Padding(
          padding: const EdgeInsets.only(left: DfSpacing.xxs),
          child: Tooltip(
            message: failed ? l10n.pendingSyncMarkFailed : l10n.pendingSyncMarkPending,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => showPendingChangesSheet(context, outbox: box),
              child: Icon(
                failed ? Icons.error_outline_rounded : Icons.cloud_upload_outlined,
                key: ValueKey(failed ? 'sync-mark-failed' : 'sync-mark-pending'),
                size: 16,
                semanticLabel: failed ? l10n.pendingSyncMarkFailed : l10n.pendingSyncMarkPending,
                color: failed ? DfColors.danger : DfColors.textTertiary,
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> showPendingChangesSheet(BuildContext context, {Outbox? outbox, ConnectivityMonitor? connectivity}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => PendingChangesSheet(outbox: outbox, connectivity: connectivity),
    );

/// Every queued write of this session, oldest first, with its state; failed
/// ones show the server's reason and Retry / Discard.
class PendingChangesSheet extends StatelessWidget {
  const PendingChangesSheet({super.key, this.outbox, this.connectivity});

  final Outbox? outbox;
  final ConnectivityMonitor? connectivity;

  @override
  Widget build(BuildContext context) {
    final box = outbox ?? Outbox.instance;
    final link = connectivity ?? ConnectivityMonitor.instance;
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: Listenable.merge([box, link.online, link.lastSyncedAt]),
      builder: (context, _) {
        final entries = box.entries;
        final online = link.online.value;
        final last = link.lastSyncedAt.value;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(DfSpacing.lg, 0, DfSpacing.lg, DfSpacing.xs),
              child: Row(children: [
                Expanded(child: Text(l10n.pendingChangesTitle, style: text.titleLarge)),
                if (box.failedCount > 1)
                  TextButton(onPressed: box.retryAllFailed, child: Text(l10n.pendingChangesRetry)),
                FilledButton.tonalIcon(
                  key: const ValueKey('pending-sync-now'),
                  onPressed: entries.isEmpty
                      ? null
                      : () {
                          link.checkNow();
                          box.flush();
                        },
                  icon: const Icon(Icons.sync_rounded, size: 18),
                  label: Text(l10n.pendingChangesSyncNow),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DfSpacing.lg),
              child: Text(
                online
                    ? (entries.isEmpty ? l10n.pendingChangesEmpty : l10n.pendingChangesHint)
                    : (last == null ? l10n.offlineBanner : l10n.offlineBannerSince(formatSyncTime(context, last))),
                style: text.bodySmall,
              ),
            ),
            const SizedBox(height: DfSpacing.sm),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: DfSpacing.lg),
                itemCount: entries.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) => _EntryTile(entry: entries[index], outbox: box),
              ),
            ),
          ]),
        );
      },
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.outbox});

  final OutboxEntry entry;
  final Outbox outbox;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final kind = switch (entry.kind) {
      OutboxKind.cell => l10n.outboxKindCell,
      OutboxKind.itemCreate => l10n.outboxKindItemCreate(context.term.item.one),
      OutboxKind.itemRename => l10n.outboxKindItemRename,
      OutboxKind.itemMove => l10n.outboxKindItemMove,
      OutboxKind.update => l10n.outboxKindUpdate(context.term.update.one, context.term.update.oneCap),
      OutboxKind.approval => l10n.outboxKindApproval,
      OutboxKind.upload => l10n.outboxKindUpload,
      OutboxKind.other => l10n.outboxKindOther,
    };
    final status = switch (entry.status) {
      OutboxStatus.failed => l10n.pendingChangesFailed(entry.error ?? ''),
      OutboxStatus.sending => l10n.pendingChangesSending,
      OutboxStatus.pending => l10n.pendingChangesWaiting,
    };
    final conflict = entry.errorCode == 'stale_version';
    final id = entry.id;
    return ListTile(
      key: ValueKey('outbox-entry-$id'),
      leading: Icon(
        entry.isFailed ? Icons.error_outline_rounded : Icons.schedule_rounded,
        color: entry.isFailed ? DfColors.danger : DfColors.textTertiary,
      ),
      title: Text(entry.label.isEmpty ? kind : '$kind · ${entry.label}', maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          '$status · ${DateFormat.Hm(context.localeTag).format(entry.createdAt)}',
          style: text.bodySmall?.copyWith(color: entry.isFailed ? DfColors.danger : null),
        ),
        if (conflict) Text(l10n.pendingChangesConflictHint, style: text.bodySmall),
        if (entry.isFailed && id != null)
          Wrap(spacing: DfSpacing.xs, children: [
            TextButton(
              key: ValueKey('outbox-retry-$id'),
              onPressed: () => outbox.retry(id),
              child: Text(conflict ? l10n.pendingChangesKeepMine : l10n.pendingChangesRetry),
            ),
            TextButton(
              key: ValueKey('outbox-discard-$id'),
              onPressed: () => outbox.discard(id),
              child: Text(l10n.pendingChangesDiscard),
            ),
          ]),
      ]),
      isThreeLine: entry.isFailed,
    );
  }
}
