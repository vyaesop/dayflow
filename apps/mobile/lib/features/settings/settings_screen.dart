import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/models/models.dart';
import '../../core/settings/org_settings.dart';
import '../../core/push/push_controller.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/locale_controller.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_avatar.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../../ui/widgets/df_text_field.dart';
import '../board/cell_editors.dart';
import '../members/members_providers.dart';

final notificationPrefsProvider = FutureProvider.autoDispose<NotificationPrefs>((ref) async {
  return NotificationPrefs.fromJson(await ApiClient.instance.get('/me/notification-prefs'));
});

/// Whether (and when) this account is scheduled for permanent deletion.
final accountDeletionProvider =
    FutureProvider.autoDispose<({DateTime? scheduledAt, int graceDays})>((ref) async {
  final json = await ApiClient.instance.get('/admin/account/deletion');
  final raw = json['scheduledAt'] as String?;
  return (
    scheduledAt: raw == null ? null : DateTime.tryParse(raw),
    graceDays: json['graceDays'] as int? ?? 30,
  );
});

/// Personal statuses in picker order; `key` is what `PATCH /me` stores.
const _personalStatuses = <({String? key, IconData icon})>[
  (key: null, icon: Icons.remove_circle_outline_rounded),
  (key: 'working_from_home', icon: Icons.home_work_outlined),
  (key: 'out_sick', icon: Icons.sick_outlined),
  (key: 'on_break', icon: Icons.coffee_outlined),
  (key: 'out_of_office', icon: Icons.luggage_outlined),
  (key: 'working_outside', icon: Icons.park_outlined),
  (key: 'family_time', icon: Icons.family_restroom_rounded),
  (key: 'do_not_disturb', icon: Icons.do_not_disturb_on_outlined),
];

String _personalStatusLabel(AppLocalizations l10n, String? key) => switch (key) {
      'working_from_home' => l10n.settingsStatusWorkingFromHome,
      'out_sick' => l10n.settingsStatusOutSick,
      'on_break' => l10n.settingsStatusOnBreak,
      'out_of_office' => l10n.settingsStatusOutOfOffice,
      'working_outside' => l10n.settingsStatusWorkingOutside,
      'family_time' => l10n.settingsStatusFamilyTime,
      'do_not_disturb' => l10n.settingsStatusDoNotDisturb,
      _ => l10n.settingsStatusNone,
    };

/// Display name of an account role ("admin" → "Admin"); unknown roles are
/// shown as the server sent them.
String accountRoleLabel(AppLocalizations l10n, String role) => switch (role) {
      'admin' => l10n.settingsRoleAdmin,
      'member' => l10n.settingsRoleMember,
      'viewer' => l10n.settingsRoleViewer,
      'guest' => l10n.settingsRoleGuest,
      _ => role,
    };

/// Editable profile plus account info and the account switcher.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _saving = false;

  Future<void> _patch(Map<String, dynamic> body) async {
    setState(() => _saving = true);
    try {
      final json = await ApiClient.instance.patch('/me', body: body);
      ref.read(authControllerProvider.notifier).updateMe(Me.fromJson(json));
      if (mounted) showDfToast(context, context.l10n.commonSaved);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Personal time zone; empty follows the organisation's.
  Future<void> _editTimezone() async {
    final l10n = context.l10n;
    final current = context.org.userTimezone ?? '';
    final value = await promptForText(context, title: l10n.settingsTimezone, initial: current, hint: l10n.orgTimezoneHint);
    if (value == null || value.trim() == current) return;
    await _patch({'timezone': value.trim().isEmpty ? null : value.trim()});
    ref.invalidate(orgSettingsProvider);
  }

  /// Personal calendar display; "organisation default" clears the override.
  Future<void> _editCalendar() async {
    final l10n = context.l10n;
    final org = context.org;
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final option in const ['', 'gregorian', 'ethiopian', 'both'])
            ListTile(
              title: Text(option.isEmpty
                  ? l10n.settingsFollowOrg(calendarLabel(l10n, org.locale.calendar))
                  : calendarLabel(l10n, option)),
              trailing: (org.userCalendar ?? '') == option ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(sheetContext, option),
            ),
        ]),
      ),
    );
    if (picked == null || picked == (org.userCalendar ?? '')) return;
    await _patch({'calendarDisplay': picked.isEmpty ? null : picked});
    ref.invalidate(orgSettingsProvider);
  }

  Future<void> _editName(Me me) async {
    final name = await promptForText(context, title: context.l10n.settingsYourName, initial: me.fullName);
    if (name == null || name.isEmpty || name == me.fullName) return;
    await _patch({'fullName': name});
  }

  Future<void> _uploadAvatar() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    final file = picked?.files.firstOrNull;
    if (file == null || file.bytes == null || !mounted) return;
    setState(() => _saving = true);
    try {
      final json = await ApiClient.instance.postMultipart(
        '/me/avatar',
        bytes: file.bytes!,
        filename: file.name,
      );
      ref.read(authControllerProvider.notifier).updateMe(Me.fromJson(json));
      if (mounted) showDfToast(context, context.l10n.settingsPhotoUpdated);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsChangePassword, style: Theme.of(dialogContext).textTheme.titleMedium),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DfTextField(controller: current, label: l10n.settingsCurrentPassword, obscure: true, autofocus: true),
          const SizedBox(height: DfSpacing.sm),
          DfTextField(controller: next, label: l10n.settingsNewPassword, obscure: true),
          const SizedBox(height: DfSpacing.xs),
          Text(
            l10n.settingsChangePasswordNote,
            style: Theme.of(dialogContext).textTheme.labelSmall,
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.settingsChange)),
        ],
      ),
    );
    if (confirmed != true) {
      current.dispose();
      next.dispose();
      return;
    }
    try {
      await ApiClient.instance.post('/auth/password/change', body: {
        'currentPassword': current.text,
        'newPassword': next.text,
      });
      if (mounted) showDfToast(context, l10n.settingsPasswordChanged);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      current.dispose();
      next.dispose();
    }
  }

  Future<void> _sendFeedback() async {
    final l10n = context.l10n;
    final message = await promptForText(context, title: l10n.settingsSendFeedback, hint: l10n.settingsFeedbackHint);
    if (message == null || message.isEmpty) return;
    try {
      await ApiClient.instance.post('/me/feedback', body: {'message': message});
      if (mounted) showDfToast(context, l10n.settingsFeedbackSent);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _toggleNotificationPref({bool? email, bool? push}) async {
    try {
      await ApiClient.instance.patch('/me/notification-prefs', body: {
        'emailEnabled': ?email,
        'pushEnabled': ?push,
      });
      ref.invalidate(notificationPrefsProvider);
      if (push == true) await ref.read(pushControllerProvider).start(ask: true);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _scheduleAccountDeletion(Me me, int graceDays) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsDeleteAccountTitle(me.account.name), style: Theme.of(dialogContext).textTheme.titleMedium),
        content: Text(
          l10n.settingsDeleteAccountBody(graceDays, context.term.board.many, context.term.item.many),
          style: Theme.of(dialogContext).textTheme.bodySmall,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.settingsKeepAccount)),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.settingsScheduleDeletion, style: const TextStyle(color: DfColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiClient.instance.post('/admin/account/deletion');
      ref.invalidate(accountDeletionProvider);
      if (mounted) showDfToast(context, l10n.settingsDeletionScheduled(graceDays));
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _cancelAccountDeletion() async {
    try {
      await ApiClient.instance.delete('/admin/account/deletion');
      ref.invalidate(accountDeletionProvider);
      if (mounted) showDfToast(context, context.l10n.settingsDeletionCancelled);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _editStatus(Me me) async {
    final picked = await showModalBottomSheet<({String? key, IconData icon})>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(DfSpacing.md),
              child: Text(sheetContext.l10n.settingsSetStatus, style: Theme.of(sheetContext).textTheme.titleMedium),
            ),
            for (final status in _personalStatuses)
              ListTile(
                leading: Icon(status.icon, color: DfColors.primary, size: 20),
                title: Text(_personalStatusLabel(sheetContext.l10n, status.key)),
                trailing: status.key == me.personalStatus
                    ? const Icon(Icons.check_rounded, color: DfColors.primary)
                    : null,
                onTap: () => Navigator.pop(sheetContext, status),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await _patch({'personalStatus': picked.key});
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final me = auth is SignedIn ? auth.me : null;
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;

    if (me == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.navSettings), leading: BackButton(onPressed: () => context.pop())),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navSettings),
        leading: BackButton(onPressed: () => context.pop()),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: DfSpacing.md),
              child: Center(
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            ),
        ],
      ),
      body: DfMaxWidth(
        child: ListView(
        padding: const EdgeInsets.all(DfSpacing.md),
        children: [
          Center(
            child: Column(children: [
              // Tapping the avatar uploads a new photo (photos-from-device;
              // the design's selfie option needs a camera plugin).
              Semantics(
                button: true,
                label: l10n.settingsChangePhoto,
                child: GestureDetector(
                  onTap: _uploadAvatar,
                  child: Stack(children: [
                    DfAvatar(name: me.fullName, seed: me.id, imageUrl: me.avatarUrl, size: 72),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: DfColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
                        ),
                        child: const Icon(Icons.photo_camera_rounded, size: 12, color: Colors.white),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: DfSpacing.xs),
              Text(me.fullName, style: text.titleLarge),
              Text(me.email, style: text.bodySmall),
            ]),
          ),
          const SizedBox(height: DfSpacing.lg),
          Text(l10n.settingsProfile, style: text.labelMedium),
          const SizedBox(height: DfSpacing.xs),
          DfCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              _EditRow(label: l10n.settingsName, value: me.fullName, onTap: () => _editName(me)),
              const Divider(height: 1),
              _EditRow(
                label: l10n.settingsStatus,
                value: _personalStatusLabel(l10n, me.personalStatus),
                onTap: () => _editStatus(me),
              ),
              const Divider(height: 1),
              _EditRow(label: l10n.settingsEmail, value: me.email, onTap: null),
              const Divider(height: 1),
              _EditRow(label: l10n.settingsPassword, value: l10n.settingsChange, onTap: _changePassword),
              const Divider(height: 1),
              _EditRow(
                key: const ValueKey('settings-security'),
                label: l10n.acctSecurityTitle,
                value: l10n.settingsManage,
                onTap: () => context.push('/settings/security'),
              ),
              const Divider(height: 1),
              _EditRow(
                label: l10n.settingsTimezone,
                value: context.org.userTimezone ?? l10n.settingsFollowOrg(context.org.locale.timezone),
                onTap: _editTimezone,
              ),
              const Divider(height: 1),
              _EditRow(
                label: l10n.settingsCalendarDisplay,
                value: context.org.userCalendar != null
                    ? calendarLabel(l10n, context.org.userCalendar!)
                    : l10n.settingsFollowOrg(calendarLabel(l10n, context.org.locale.calendar)),
                onTap: _editCalendar,
              ),
            ]),
          ),
          const SizedBox(height: DfSpacing.md),
          Text(l10n.settingsNotificationsSection, style: text.labelMedium),
          const SizedBox(height: DfSpacing.xs),
          Consumer(builder: (context, ref, _) {
            final prefs = ref.watch(notificationPrefsProvider);
            return DfCard(
              padding: EdgeInsets.zero,
              child: prefs.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(DfSpacing.md),
                  child: Center(
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                ),
                error: (error, _) => Padding(
                  padding: const EdgeInsets.all(DfSpacing.md),
                  child: Text('$error', style: text.bodySmall),
                ),
                data: (p) => Column(children: [
                  SwitchListTile(
                    value: p.pushEnabled,
                    onChanged: (value) => _toggleNotificationPref(push: value),
                    title: Text(l10n.settingsPushNotifications, style: text.titleSmall),
                    subtitle: Text(l10n.settingsPushNotificationsSubtitle, style: text.bodySmall),
                    dense: true,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    value: p.emailEnabled,
                    onChanged: (value) => _toggleNotificationPref(email: value),
                    title: Text(l10n.settingsEmailNotifications, style: text.titleSmall),
                    subtitle: Text(l10n.settingsEmailNotificationsSubtitle, style: text.bodySmall),
                    dense: true,
                  ),
                ]),
              ),
            );
          }),
          const SizedBox(height: DfSpacing.md),
          Text(l10n.settingsPreferences, style: text.labelMedium),
          const SizedBox(height: DfSpacing.xs),
          DfCard(padding: EdgeInsets.zero, child: const LanguageTile()),
          const SizedBox(height: DfSpacing.md),
          Text(l10n.settingsSupport, style: text.labelMedium),
          const SizedBox(height: DfSpacing.xs),
          DfCard(
            padding: EdgeInsets.zero,
            child: _EditRow(label: l10n.settingsSendFeedback, value: '', onTap: _sendFeedback),
          ),
          const SizedBox(height: DfSpacing.md),
          Text(l10n.settingsAccount, style: text.labelMedium),
          const SizedBox(height: DfSpacing.xs),
          DfCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              _EditRow(label: l10n.settingsAccount, value: me.account.name, onTap: null),
              const Divider(height: 1),
              _EditRow(label: l10n.settingsYourRole, value: accountRoleLabel(l10n, me.account.role), onTap: null),
              const Divider(height: 1),
              _EditRow(
                label: l10n.settingsMembers,
                value: l10n.settingsManage,
                onTap: () => context.push('/members'),
              ),
              const Divider(height: 1),
              _EditRow(
                label: l10n.orgSettingsTitle,
                value: me.account.role == 'admin' ? l10n.settingsManage : '',
                onTap: () => context.push('/settings/organisation'),
              ),
              if (me.account.role == 'admin') ...[
                const Divider(height: 1),
                _EditRow(
                  key: const ValueKey('settings-admin'),
                  label: l10n.admTitle,
                  value: l10n.settingsManage,
                  onTap: () => context.push('/admin'),
                ),
                const Divider(height: 1),
                _EditRow(
                  key: const ValueKey('settings-packs'),
                  label: l10n.packsTitle,
                  value: l10n.settingsManage,
                  onTap: () => context.push('/settings/packs'),
                ),
              ],
            ]),
          ),
          if (me.accounts.length > 1) ...[
            const SizedBox(height: DfSpacing.md),
            Text(l10n.settingsSwitchAccount, style: text.labelMedium),
            const SizedBox(height: DfSpacing.xs),
            for (final account in me.accounts)
              Padding(
                padding: const EdgeInsets.only(bottom: DfSpacing.xs),
                child: DfCard(
                  padding: const EdgeInsets.all(DfSpacing.sm),
                  onTap: account.id == me.account.id
                      ? null
                      : () async {
                          await ref.read(authControllerProvider.notifier).switchAccount(account.id);
                          ref.invalidate(memberDirectoryProvider);
                          if (context.mounted) showDfToast(context, l10n.settingsSwitchedTo(account.name));
                        },
                  child: Row(children: [
                    DfAvatar(name: account.name, seed: account.id, size: 36),
                    const SizedBox(width: DfSpacing.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(account.name, style: text.titleMedium),
                        Text(accountRoleLabel(l10n, account.role), style: text.labelSmall),
                      ]),
                    ),
                    if (account.id == me.account.id)
                      const Icon(Icons.check_circle_rounded, color: DfColors.primary),
                  ]),
                ),
              ),
          ],
          if (me.account.role == 'admin') ...[
            const SizedBox(height: DfSpacing.md),
            Text(l10n.settingsDangerZone, style: text.labelMedium),
            const SizedBox(height: DfSpacing.xs),
            Consumer(builder: (context, ref, _) {
              final deletion = ref.watch(accountDeletionProvider);
              return deletion.when(
                loading: () => const SizedBox.shrink(),
                error: (error, stackTrace) => const SizedBox.shrink(),
                data: (status) => status.scheduledAt == null
                    ? DfCard(
                        padding: EdgeInsets.zero,
                        child: _EditRow(
                          label: l10n.settingsDeleteThisAccount,
                          value: l10n.settingsGracePeriod(status.graceDays),
                          onTap: () => _scheduleAccountDeletion(me, status.graceDays),
                        ),
                      )
                    : DfCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            const Icon(Icons.warning_amber_rounded, color: DfColors.danger, size: 20),
                            const SizedBox(width: DfSpacing.xs),
                            Expanded(
                              child: Text(
                                l10n.settingsDeletionDate(DfFormat.date(context, status.scheduledAt!.toLocal())),
                                style: text.titleSmall?.copyWith(color: DfColors.danger),
                              ),
                            ),
                          ]),
                          const SizedBox(height: DfSpacing.sm),
                          DfButton(
                            label: l10n.settingsCancelDeletion,
                            variant: DfButtonVariant.tonal,
                            onPressed: _cancelAccountDeletion,
                          ),
                        ]),
                      ),
              );
            }),
          ],
          const SizedBox(height: DfSpacing.lg),
          DfButton(
            label: l10n.settingsLogOut,
            variant: DfButtonVariant.danger,
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
      )),
    );
  }
}

class _EditRow extends StatelessWidget {
  const _EditRow({super.key, required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.sm),
        child: Row(children: [
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          if (onTap != null)
            const Padding(
              padding: EdgeInsets.only(left: DfSpacing.xxs),
              child: Icon(Icons.chevron_right_rounded, size: 18, color: DfColors.textTertiary),
            ),
        ]),
      ),
    );
  }
}

/// "Gregorian" / "Ethiopian" / "Both".
String calendarLabel(AppLocalizations l10n, String calendar) => switch (calendar) {
      'ethiopian' => l10n.orgCalendarEthiopian,
      'both' => l10n.orgCalendarBoth,
      _ => l10n.orgCalendarGregorian,
    };
