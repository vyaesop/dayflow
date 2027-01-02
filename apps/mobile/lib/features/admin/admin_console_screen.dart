import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/settings/org_settings.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../members/members_providers.dart';
import 'admin_audit.dart';
import 'admin_billing.dart';
import 'admin_developer.dart';
import 'admin_import.dart';
import 'admin_members.dart';
import 'admin_security.dart';
import 'admin_sso.dart';

/// Sections of the admin console, in menu order. A section tied to an
/// organisation feature flag is hidden while the flag is off.
enum AdminSection {
  members('members', Icons.people_alt_outlined, null),
  teams('teams', Icons.groups_2_outlined, null),
  security('security', Icons.shield_outlined, null),
  sso('sso', Icons.vpn_key_outlined, OrgFeature.sso),
  audit('audit', Icons.receipt_long_outlined, null),
  billing('billing', Icons.credit_card_rounded, null),
  apiTokens('api', Icons.key_rounded, OrgFeature.publicApi),
  webhooks('webhooks', Icons.webhook_rounded, OrgFeature.webhooks),
  importExport('data', Icons.import_export_rounded, OrgFeature.importExport);

  const AdminSection(this.slug, this.icon, this.feature);

  final String slug;
  final IconData icon;
  final OrgFeature? feature;

  static AdminSection? bySlug(String? slug) => AdminSection.values.where((s) => s.slug == slug).firstOrNull;

  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      members => l10n.admSectionMembers,
      teams => l10n.admSectionTeams,
      security => l10n.admSectionSecurity,
      sso => l10n.admSectionSso,
      audit => l10n.admSectionAudit,
      billing => l10n.billTitle,
      apiTokens => l10n.admSectionApi,
      webhooks => l10n.admSectionWebhooks,
      importExport => l10n.admSectionData,
    };
  }

  String blurb(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      members => l10n.admSectionMembersBlurb,
      teams => l10n.admSectionTeamsBlurb,
      security => l10n.admSectionSecurityBlurb,
      sso => l10n.admSectionSsoBlurb,
      audit => l10n.admSectionAuditBlurb,
      billing => l10n.billBlurb,
      apiTokens => l10n.admSectionApiBlurb,
      webhooks => l10n.admSectionWebhooksBlurb,
      importExport => l10n.admSectionDataBlurb(context.term.board.one),
    };
  }

  Widget body() => switch (this) {
        members => const AdminMembersSection(),
        teams => const AdminTeamsSection(),
        security => const AdminSecuritySection(),
        sso => const AdminSsoSection(),
        audit => const AdminAuditSection(),
        billing => const AdminBillingSection(),
        apiTokens => const AdminApiTokensSection(),
        webhooks => const AdminWebhooksSection(),
        importExport => const AdminImportExportSection(),
      };
}

/// Sections this organisation shows (feature flags applied). Billing exists
/// only where the server has it switched on.
List<AdminSection> visibleAdminSections(BuildContext context, {bool billing = false}) => [
      for (final s in AdminSection.values)
        if (s == AdminSection.billing ? billing : s.feature == null || context.featureOn(s.feature!)) s,
    ];

/// Admin console (`/admin`, `/admin/<section>`): a section menu beside the
/// selected section on wide windows; the menu, then a pushed section on
/// phones. Admins only — the server refuses everything here to others too.
class AdminConsoleScreen extends ConsumerWidget {
  const AdminConsoleScreen({super.key, this.section});

  /// Slug from the route; null shows the menu (phones) or the first section.
  final String? section;

  static const _wideBreakpoint = 840.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final isAdmin = ref.watch(canManageMembersProvider);
    final back = BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/settings'));
    if (!isAdmin) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.admTitle), leading: back),
        body: Center(child: Text(l10n.admAdminOnly, key: const ValueKey('admin-only'))),
      );
    }
    final sections = visibleAdminSections(context, billing: ref.watch(billingProvider).valueOrNull != null);
    final requested = AdminSection.bySlug(section);
    final current = requested != null && sections.contains(requested) ? requested : null;

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= _wideBreakpoint;
      if (wide) {
        final selected = current ?? sections.first;
        return Scaffold(
          appBar: AppBar(title: Text(l10n.admTitle), leading: back),
          body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 248,
              child: _SectionMenu(sections: sections, selected: selected, dense: true),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: _SectionPane(key: ValueKey('admin-pane-${selected.slug}'), section: selected),
            ),
          ]),
        );
      }
      if (current == null) {
        return Scaffold(
          appBar: AppBar(title: Text(l10n.admTitle), leading: back),
          body: _SectionMenu(sections: sections, selected: null),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: Text(current.label(context)),
          leading: BackButton(onPressed: () => context.go('/admin')),
        ),
        body: _SectionPane(key: ValueKey('admin-pane-${current.slug}'), section: current, showHeader: false),
      );
    });
  }
}

class _SectionMenu extends StatelessWidget {
  const _SectionMenu({required this.sections, required this.selected, this.dense = false});

  final List<AdminSection> sections;
  final AdminSection? selected;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      key: const ValueKey('admin-menu'),
      padding: const EdgeInsets.symmetric(vertical: DfSpacing.xs),
      children: [
        for (final s in sections)
          ListTile(
            key: ValueKey('admin-nav-${s.slug}'),
            leading: Icon(s.icon, color: s == selected ? DfColors.primary : null),
            title: Text(s.label(context), style: text.titleSmall?.copyWith(color: s == selected ? DfColors.primary : null)),
            subtitle: dense ? null : Text(s.blurb(context), style: text.bodySmall),
            selected: s == selected,
            trailing: dense ? null : const Icon(Icons.chevron_right_rounded),
            onTap: () => context.go('/admin/${s.slug}'),
          ),
      ],
    );
  }
}

class _SectionPane extends StatelessWidget {
  const _SectionPane({super.key, required this.section, this.showHeader = true});

  final AdminSection section;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return DfMaxWidth(
      maxWidth: 1000,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (showHeader)
          Padding(
            padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: Text(section.label(context), style: text.titleLarge)),
              Text(section.blurb(context), style: text.bodySmall),
            ]),
          ),
        Expanded(child: section.body()),
      ]),
    );
  }
}
