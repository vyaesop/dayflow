import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/settings/org_settings.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/admin/admin_api.dart';
import 'package:dayflow/features/admin/admin_common.dart';
import 'package:dayflow/features/admin/admin_console_screen.dart';
import 'package:dayflow/features/admin/admin_import.dart';
import 'package:dayflow/features/admin/cidr.dart';
import 'package:dayflow/features/home/home_providers.dart';
import 'package:dayflow/features/members/members_providers.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/ui/widgets/df_button.dart';
import 'package:dayflow/l10n/terminology.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const desktop = Size(1280, 900);
const phone = Size(390, 844);

class FakeAdminApi extends AdminApi {
  final calls = <String, Object?>{};
  bool verifiedDomain = false;
  bool ssoConfigured = false;

  @override
  Future<AdminDirectory> directory() async => AdminDirectory.fromJson({
        'members': [
          {'userId': 'u-me', 'fullName': 'Abebe Admin', 'email': 'abebe@plan.gov.et', 'role': 'admin', 'status': 'active', 'isYou': true, 'twoFactor': true, 'lastActiveAt': DateTime.now().toIso8601String()},
          {'userId': 'u-2', 'fullName': 'Sara Planner', 'email': 'sara@plan.gov.et', 'role': 'member', 'status': 'active', 'twoFactor': false, 'lastActiveAt': null},
          {'userId': 'u-3', 'fullName': 'Old Staff', 'email': 'old@plan.gov.et', 'role': 'viewer', 'status': 'deactivated'},
        ],
        'invitations': [
          {'id': 'inv-1', 'email': 'new@plan.gov.et', 'role': 'member', 'expiresAt': '2027-01-01T00:00:00Z'},
        ],
      });

  @override
  Future<int> revokeMemberSessions(String userId) async {
    calls['revokeMemberSessions'] = userId;
    return 2;
  }

  @override
  Future<List<TeamSummary>> teams() async => [TeamSummary.fromJson({'id': 't-1', 'name': 'Planning unit', 'memberCount': 3, 'color': 'green'})];

  @override
  Future<TeamSummary> createTeam({required String name, String? description, List<String> memberIds = const []}) async {
    calls['createTeam'] = name;
    return TeamSummary(id: 't-2', name: name);
  }

  @override
  Future<SecurityPolicy> policy() async => SecurityPolicy.fromJson({
        'require2fa': false,
        'ipAllowlist': <String>[],
        'yourIp': '196.188.10.5',
        'passwordPolicy': {'minLength': 12, 'historyCount': 5, 'breachCheck': true},
      });

  @override
  Future<SecurityPolicy> updatePolicy({bool? require2fa, List<String>? ipAllowlist}) async {
    calls['updatePolicy'] = {'require2fa': require2fa, 'ipAllowlist': ipAllowlist};
    return policy();
  }

  @override
  Future<List<SessionInfo>> accountSessions() async => [
        SessionInfo.fromJson({'id': 's-1', 'current': true, 'authMethod': 'password', 'mfa': true, 'userId': 'u-me', 'fullName': 'Abebe Admin', 'userAgent': 'Mozilla/5.0 (Windows NT 10.0) Chrome/130', 'ip': '196.188.10.5'}),
        SessionInfo.fromJson({'id': 's-2', 'current': false, 'authMethod': 'sso_saml', 'mfa': false, 'userId': 'u-2', 'fullName': 'Sara Planner', 'userAgent': 'Dart/3.5 (dart:io)', 'ip': '10.0.0.2'}),
      ];

  @override
  Future<void> revokeAccountSession(String id) async => calls['revokeAccountSession'] = id;

  @override
  Future<SsoConfig> sso() async => SsoConfig.fromJson({
        'configured': ssoConfigured,
        'protocol': ssoConfigured ? 'oidc' : null,
        'enabled': ssoConfigured,
        'enforce': false,
        'jitProvisioning': false,
        'defaultRole': 'member',
        'oidc': {'redirectUri': 'https://api.dayflow.test/v1/auth/sso/oidc/callback', 'hasClientSecret': false},
        'saml': {
          'spEntityId': 'https://api.dayflow.test/v1/auth/sso/saml/acc-1',
          'acsUrl': 'https://api.dayflow.test/v1/auth/sso/saml/acc-1/acs',
          'spMetadataUrl': 'https://api.dayflow.test/v1/auth/sso/saml/acc-1/metadata',
        },
        'domains': [
          {'id': 'd-1', 'domain': 'plan.gov.et', 'verified': verifiedDomain, 'txtRecordName': '_dayflow-verification.plan.gov.et', 'txtRecordValue': 'dayflow-verify=abc123'},
        ],
      });

  @override
  Future<SsoConfig> saveSso(Map<String, dynamic> body) async {
    calls['saveSso'] = body;
    return sso();
  }

  @override
  Future<SsoDomain> verifyDomain(String id) async {
    calls['verifyDomain'] = id;
    throw const ApiException('not found', statusCode: 400, data: {'code': 'txt_record_not_found'});
  }

  @override
  Future<ScimStatus> scim() async => const ScimStatus(baseUrl: 'https://api.dayflow.test/v1/scim/v2');

  @override
  Future<({String token, ScimStatus status})> rotateScim() async =>
      (token: 'dfs_secret_scim_token', status: const ScimStatus(baseUrl: 'x', active: true));

  final auditQueries = <Map<String, dynamic>>[];

  @override
  Future<AuditPage> audit(AuditFilter filter, {int? cursor}) async {
    auditQueries.add(filter.query(cursor: cursor));
    if (cursor != null) {
      return AuditPage.fromJson({
        'entries': [
          {'id': 1, 'action': 'auth.logout', 'actorType': 'user', 'actorUserId': 'u-2', 'createdAt': '2026-11-01T08:00:00Z'},
        ],
      });
    }
    return AuditPage.fromJson({
      'entries': [
        {'id': 3, 'action': 'auth.login.failed', 'actorType': 'user', 'actorUserId': 'u-2', 'ip': '10.0.0.2', 'metadata': {'method': 'password', 'reason': 'bad_password'}, 'createdAt': '2026-11-20T08:00:00Z'},
        {'id': 2, 'action': 'scim.user_created', 'actorType': 'scim', 'metadata': <String, dynamic>{}, 'createdAt': '2026-11-19T08:00:00Z'},
      ],
      'nextCursor': 2,
    });
  }

  @override
  Future<String> auditCsv(AuditFilter filter) async => 'id,action\n3,auth.login.failed\n';

  @override
  Future<List<ApiScopeInfo>> scopes() async => const [
        ApiScopeInfo(scope: 'boards:read', description: 'Read boards'),
        ApiScopeInfo(scope: 'automations:write', description: 'Change automations'),
        ApiScopeInfo(scope: 'admin', description: 'Everything', accountTokensOnly: true),
      ];

  @override
  Future<List<ApiTokenInfo>> tokens({bool all = false}) async => [
        ApiTokenInfo.fromJson({
          'id': 'tok-1',
          'name': 'Reporting',
          'kind': 'personal',
          'display': 'dfp_…9fQ2',
          'scopes': ['boards:read'],
          'status': 'active',
          'lastUsedAt': DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
          'lastUsedIp': '10.1.1.1',
        }),
      ];

  @override
  Future<ApiTokenInfo> createToken({required String name, required List<String> scopes, required String kind, int? expiresInDays}) async {
    calls['createToken'] = {'name': name, 'scopes': scopes, 'kind': kind, 'expiresInDays': expiresInDays};
    return ApiTokenInfo.fromJson({'id': 'tok-2', 'name': name, 'kind': kind, 'display': 'dfp_…abcd', 'scopes': scopes, 'status': 'active', 'token': 'dfp_full_secret_abcd'});
  }

  @override
  Future<void> revokeToken(String id) async => calls['revokeToken'] = id;

  @override
  Future<List<String>> webhookEventTypes() async => ['item.created', 'status.changed', 'member.joined'];

  @override
  Future<List<WebhookInfo>> webhooks() async => [
        WebhookInfo.fromJson({
          'id': 'wh-1',
          'url': 'https://hooks.plan.gov.et/dayflow',
          'events': ['*'],
          'enabled': false,
          'scope': 'account',
          'disabledReason': 'failures',
          'consecutiveFailures': 20,
        }),
      ];

  @override
  Future<WebhookInfo> updateWebhook(String id, Map<String, dynamic> patch) async {
    calls['updateWebhook'] = patch;
    return (await webhooks()).first;
  }

  @override
  Future<WebhookInfo> createWebhook({required String url, required List<String> events, String? boardId, String? description}) async {
    calls['createWebhook'] = {'url': url, 'events': events, 'boardId': boardId};
    return WebhookInfo.fromJson({'id': 'wh-2', 'url': url, 'events': events, 'enabled': true, 'scope': 'account', 'secret': 'whsec_once'});
  }

  @override
  Future<List<WebhookDelivery>> deliveries(String id) async => [
        WebhookDelivery.fromJson({'id': 'd-9', 'eventType': 'item.created', 'status': 'failed', 'attempts': 3, 'lastStatusCode': 500, 'lastLatencyMs': 120}),
      ];

  @override
  Future<void> redeliver(String id, String deliveryId) async => calls['redeliver'] = deliveryId;

  @override
  Future<StorageUsage> storage() async => const StorageUsage(files: 12, versions: 20, storedBytes: 5 * 1024 * 1024, versionBytes: 8 * 1024 * 1024);

  @override
  Future<ImportJob> uploadImport({required List<int> bytes, required String fileName, String source = 'auto'}) async {
    calls['upload'] = {'fileName': fileName, 'source': source};
    return ImportJob.fromJson({
      'id': 'imp-1',
      'status': 'uploaded',
      'preview': {
        'source': 'jira',
        'headers': ['Summary', 'Status', 'Assignee', 'Due date'],
        'columns': [
          {'index': 0, 'header': 'Summary', 'samples': ['Draft plan'], 'suggestedType': 'text', 'distinctCount': 3, 'emptyCount': 0},
          {'index': 1, 'header': 'Status', 'samples': ['In Prog', 'Done'], 'suggestedType': 'status', 'distinctValues': ['In Prog', 'Done'], 'distinctCount': 2, 'emptyCount': 0},
          {'index': 2, 'header': 'Assignee', 'samples': ['J. Smith'], 'suggestedType': 'people', 'distinctValues': ['J. Smith'], 'distinctCount': 1, 'emptyCount': 1, 'peopleMatchRate': 0.5},
          {'index': 3, 'header': 'Due date', 'samples': ['12/Jan/26 10:30 AM'], 'suggestedType': 'date', 'distinctCount': 1, 'emptyCount': 0, 'dateParseRate': 1.0},
        ],
        'suggestedMapping': {
          'nameColumn': 0,
          'groupColumns': <int>[],
          'dateOrder': 'auto',
          'columns': [
            {'index': 1, 'action': 'create', 'type': 'status', 'title': 'Status'},
            {'index': 2, 'action': 'create', 'type': 'people', 'title': 'Assignee'},
            {'index': 3, 'action': 'create', 'type': 'date', 'title': 'Due date'},
          ],
        },
        'warnings': <String>[],
      },
    });
  }

  @override
  Future<ImportJob> startImport(String id, Map<String, dynamic> mapping) async {
    calls['startImport'] = mapping;
    return ImportJob.fromJson({'id': id, 'status': 'queued'});
  }

  @override
  Future<ImportJob> importStatus(String id) async => ImportJob.fromJson({
        'id': id,
        'status': 'completed',
        'boardId': 'b-9',
        'progress': {'totalRows': 3, 'processedRows': 3, 'createdItems': 3, 'createdSubitems': 0, 'errorCount': 1, 'percent': 100},
        'errors': [
          {'row': 3, 'column': 'Assignee', 'message': 'No member matches "Nobody"'},
        ],
      });
}

OrgSettings _org({Map<String, bool> features = const {}}) => OrgSettings.fromJson({
      'account': {'id': 'acc-1', 'name': 'Planning Commission', 'slug': 'pc'},
      'branding': const <String, dynamic>{},
      'terminology': const <String, dynamic>{},
      'locale': const <String, dynamic>{},
      'effective': const {'language': 'en'},
      'features': features,
      'user': const <String, dynamic>{},
      'canEdit': true,
    });

final _workspaces = [
  WorkspaceSummary.fromJson({
    'id': 'ws-1',
    'name': 'Planning',
    'boards': [
      {'id': 'b-1', 'name': 'National plan', 'workspaceId': 'ws-1'},
    ],
  }),
];

Future<void> pumpConsole(
  WidgetTester tester,
  FakeAdminApi api, {
  String location = '/admin',
  Size size = desktop,
  bool admin = true,
  Map<String, bool> features = const {},
  List<String>? saved,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final settings = _org(features: features);
  final router = GoRouter(initialLocation: location, routes: [
    GoRoute(path: '/admin', builder: (context, state) => const AdminConsoleScreen()),
    GoRoute(path: '/admin/:section', builder: (context, state) => AdminConsoleScreen(section: state.pathParameters['section'])),
    GoRoute(path: '/settings', builder: (context, state) => const Scaffold(body: Text('settings'))),
    GoRoute(path: '/boards/:id', builder: (context, state) => Scaffold(body: Text('board ${state.pathParameters['id']}'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      adminApiProvider.overrideWithValue(api),
      canManageMembersProvider.overrideWithValue(admin),
      workspacesProvider.overrideWith((ref) async => _workspaces),
      adminPollIntervalProvider.overrideWithValue(const Duration(milliseconds: 10)),
      adminFileSaverProvider.overrideWithValue((name, bytes, {bool isText = false}) async {
        saved?.add(name);
        return FileSaveOutcome.saved;
      }),
      importFilePickerProvider.overrideWithValue(() async => (name: 'jira-export.csv', bytes: [1, 2, 3])),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      theme: dayflowLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => OrgScope(settings: settings, child: child!),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

void main() {
  group('console shell', () {
    testWidgets('members who are not admins see a notice', (tester) async {
      await pumpConsole(tester, FakeAdminApi(), admin: false);
      expect(find.byKey(const ValueKey('admin-only')), findsOneWidget);
    });

    testWidgets('desktop shows the menu beside the first section; flags hide sections', (tester) async {
      await pumpConsole(tester, FakeAdminApi(), features: {'webhooks': false, 'sso': false});
      expect(find.byKey(const ValueKey('admin-menu')), findsOneWidget);
      expect(find.byKey(const ValueKey('admin-members')), findsOneWidget);
      expect(find.byKey(const ValueKey('admin-nav-webhooks')), findsNothing);
      expect(find.byKey(const ValueKey('admin-nav-sso')), findsNothing);
      expect(find.byKey(const ValueKey('admin-nav-api')), findsOneWidget);
      await tapKey(tester, 'admin-nav-security');
      expect(find.byKey(const ValueKey('admin-security')), findsOneWidget);
    });

    testWidgets('phone shows the menu, then the section full screen', (tester) async {
      await pumpConsole(tester, FakeAdminApi(), size: phone);
      expect(find.byKey(const ValueKey('admin-members')), findsNothing);
      await tapKey(tester, 'admin-nav-members');
      expect(find.byKey(const ValueKey('admin-members')), findsOneWidget);
      expect(find.byKey(const ValueKey('admin-menu')), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('admin-menu')), findsOneWidget);
    });
  });

  for (final (name, size) in [('desktop', desktop), ('phone', phone)]) {
    group('members ($name)', () {
      testWidgets('lists role, status, last activity and 2FA; signs a member out everywhere', (tester) async {
        final api = FakeAdminApi();
        await pumpConsole(tester, api, location: '/admin/members', size: size);
        expect(find.text('Sara Planner'), findsOneWidget);
        expect(find.textContaining('Last active never'), findsWidgets);
        expect(find.text('2FA'), findsOneWidget);
        expect(find.text('new@plan.gov.et'), findsOneWidget);
        await tapKey(tester, 'admin-member-menu-u-2');
        await tester.tap(find.byKey(const ValueKey('admin-revoke-sessions-u-2')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('confirm-action')));
        await tester.pumpAndSettle();
        expect(api.calls['revokeMemberSessions'], 'u-2');
        expect(find.text('2 sessions signed out'), findsOneWidget);
      });
    });

    group('security ($name)', () {
      testWidgets('IP allowlist validates CIDRs and refuses to lock the admin out', (tester) async {
        final api = FakeAdminApi();
        await pumpConsole(tester, api, location: '/admin/security', size: size);
        expect(find.byKey(const ValueKey('password-policy')), findsOneWidget);
        expect(find.text('At least 12 characters'), findsOneWidget);

        await tester.enterText(find.byKey(const ValueKey('ip-input')), '10.0.0.0/33');
        await tapKey(tester, 'ip-add');
        expect(find.textContaining('Not a valid IP address or CIDR block: 10.0.0.0/33'), findsOneWidget);

        await tester.enterText(find.byKey(const ValueKey('ip-input')), '10.0.0.0/8');
        await tapKey(tester, 'ip-add');
        expect(find.byKey(const ValueKey('ip-lockout-warning')), findsOneWidget);
        expect(tester.widget<DfButton>(find.byKey(const ValueKey('ip-save'))).onPressed, isNull);

        await tapKey(tester, 'ip-add-mine');
        expect(find.byKey(const ValueKey('ip-lockout-warning')), findsNothing);
        await tapKey(tester, 'ip-save');
        expect(api.calls['updatePolicy'], {'require2fa': null, 'ipAllowlist': ['10.0.0.0/8', '196.188.10.5']});
      });

      testWidgets('lists organisation sessions and signs one out', (tester) async {
        final api = FakeAdminApi();
        await pumpConsole(tester, api, location: '/admin/security', size: size);
        await tester.scrollUntilVisible(find.byKey(const ValueKey('revoke-s-2')), 300,
            scrollable: find.descendant(of: find.byKey(const ValueKey('admin-security')), matching: find.byType(Scrollable)).first);
        expect(find.byKey(const ValueKey('revoke-s-1')), findsNothing); // the current session
        await tapKey(tester, 'revoke-s-2');
        await tester.tap(find.byKey(const ValueKey('confirm-action')));
        await tester.pumpAndSettle();
        expect(api.calls['revokeAccountSession'], 's-2');
      });
    });

    group('SSO ($name)', () {
      testWidgets('OIDC wizard shows the callback URL and saves the IdP details', (tester) async {
        final api = FakeAdminApi();
        await pumpConsole(tester, api, location: '/admin/sso', size: size);
        await tapKey(tester, 'sso-setup');
        expect(find.byKey(const ValueKey('sso-wizard')), findsOneWidget);
        await tapKey(tester, 'sso-next-0');
        expect(find.text('https://api.dayflow.test/v1/auth/sso/oidc/callback'), findsOneWidget);
        await tapKey(tester, 'sso-next-1');
        await tester.enterText(find.byKey(const ValueKey('sso-issuer')), 'https://login.plan.gov.et/realms/staff');
        await tester.enterText(find.byKey(const ValueKey('sso-client-id')), 'dayflow');
        await tester.enterText(find.byKey(const ValueKey('sso-client-secret')), 's3cret');
        await tester.pumpAndSettle();
        await tapKey(tester, 'sso-next-2');
        await tapKey(tester, 'sso-next-3');
        expect(api.calls['saveSso'], {
          'protocol': 'oidc',
          'enabled': true,
          'oidcIssuer': 'https://login.plan.gov.et/realms/staff',
          'oidcClientId': 'dayflow',
          'oidcClientSecret': 's3cret',
          'oidcScopes': 'openid email profile',
        });
      });

      testWidgets('SAML step lists the SP metadata to copy', (tester) async {
        await pumpConsole(tester, FakeAdminApi(), location: '/admin/sso', size: size);
        await tapKey(tester, 'sso-setup');
        await tapKey(tester, 'sso-protocol-saml');
        await tapKey(tester, 'sso-next-0');
        expect(find.byKey(const ValueKey('copy-acs')), findsOneWidget);
        expect(find.text('https://api.dayflow.test/v1/auth/sso/saml/acc-1/metadata'), findsOneWidget);
      });

      testWidgets('domain verification shows the TXT record and explains a missing record', (tester) async {
        final api = FakeAdminApi();
        await pumpConsole(tester, api, location: '/admin/sso', size: size);
        expect(find.text('dayflow-verify=abc123'), findsOneWidget);
        expect(find.text('_dayflow-verification.plan.gov.et'), findsOneWidget);
        await tapKey(tester, 'verify-plan.gov.et');
        expect(api.calls['verifyDomain'], 'd-1');
        expect(find.textContaining('TXT record was not found yet'), findsOneWidget);
      });

      testWidgets('enforcing SSO warns and explains break-glass; SCIM token shown once', (tester) async {
        final api = FakeAdminApi()
          ..ssoConfigured = true
          ..verifiedDomain = true;
        await pumpConsole(tester, api, location: '/admin/sso', size: size);
        expect(find.byKey(const ValueKey('break-glass')), findsOneWidget);
        await tapKey(tester, 'sso-enforce');
        expect(find.byKey(const ValueKey('enforce-confirm')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('enforce-confirm-yes')));
        await tester.pumpAndSettle();
        expect(api.calls['saveSso'], {'protocol': 'oidc', 'enforce': true});

        await tapKey(tester, 'scim-rotate');
        expect(find.byKey(const ValueKey('secret-once')), findsOneWidget);
        expect(find.text('dfs_secret_scim_token'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('secret-ack')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('secret-once')), findsNothing);
      });
    });

    group('audit log ($name)', () {
      testWidgets('filters, expands metadata, pages with the cursor and exports CSV', (tester) async {
        final api = FakeAdminApi();
        final saved = <String>[];
        await pumpConsole(tester, api, location: '/admin/audit', size: size, saved: saved);
        expect(find.text('auth.login.failed'), findsOneWidget);
        await tester.tap(find.text('auth.login.failed'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('audit-meta-3')), findsOneWidget);
        expect(find.textContaining('bad_password'), findsOneWidget);

        await tapKey(tester, 'audit-more');
        expect(api.auditQueries.last['cursor'], 2);
        expect(find.text('auth.logout'), findsOneWidget);

        await tapKey(tester, 'audit-action-presets');
        await tester.tap(find.text('session.*').last);
        await tester.pumpAndSettle();
        expect(api.auditQueries.last['action'], 'session.*');
        expect(api.auditQueries.last.containsKey('cursor'), isFalse);

        await tapKey(tester, 'audit-export');
        expect(saved.single, startsWith('audit-log-'));
      });
    });

    group('API tokens ($name)', () {
      testWidgets('creates a token with scopes and shows the secret once; lists last use; revokes', (tester) async {
        final api = FakeAdminApi();
        await pumpConsole(tester, api, location: '/admin/api', size: size);
        expect(find.text('Reporting'), findsOneWidget);
        expect(find.textContaining('from 10.1.1.1'), findsOneWidget);

        await tapKey(tester, 'token-create');
        await tester.enterText(find.byKey(const ValueKey('token-name')), 'Automation bot');
        await tester.pumpAndSettle();
        // Account-only scopes are locked for personal tokens.
        expect(tester.widget<CheckboxListTile>(find.byKey(const ValueKey('scope-admin'))).onChanged, isNull);
        await tapKey(tester, 'scope-automations:write');
        await tapKey(tester, 'token-create-save');
        expect(api.calls['createToken'], {
          'name': 'Automation bot',
          'scopes': ['boards:read', 'automations:write'],
          'kind': 'personal',
          'expiresInDays': 90,
        });
        expect(find.text('dfp_full_secret_abcd'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('secret-ack')));
        await tester.pumpAndSettle();

        await tapKey(tester, 'token-revoke-tok-1');
        await tester.tap(find.byKey(const ValueKey('confirm-action')));
        await tester.pumpAndSettle();
        expect(api.calls['revokeToken'], 'tok-1');
      });
    });

    group('webhooks ($name)', () {
      testWidgets('shows the auto-disabled state, re-enables, creates and redelivers', (tester) async {
        final api = FakeAdminApi();
        await pumpConsole(tester, api, location: '/admin/webhooks', size: size);
        expect(find.byKey(const ValueKey('webhook-disabled-wh-1')), findsOneWidget);
        expect(find.textContaining('repeated failed deliveries'), findsOneWidget);
        await tapKey(tester, 'webhook-enable-wh-1');
        expect(api.calls['updateWebhook'], {'enabled': true});

        await tapKey(tester, 'webhook-create');
        await tester.enterText(find.byKey(const ValueKey('webhook-url')), 'https://hooks.plan.gov.et/new');
        await tester.pumpAndSettle();
        await tapKey(tester, 'event-status.changed');
        await tapKey(tester, 'webhook-create-save');
        expect(api.calls['createWebhook'], {
          'url': 'https://hooks.plan.gov.et/new',
          'events': ['item.created', 'status.changed'],
          'boardId': null,
        });
        expect(find.text('whsec_once'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('secret-ack')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('https://hooks.plan.gov.et/dayflow'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('webhook-detail')), findsOneWidget);
        expect(find.textContaining('HTTP 500'), findsOneWidget);
        await tapKey(tester, 'redeliver-d-9');
        expect(api.calls['redeliver'], 'd-9');
      });
    });

    group('import / export ($name)', () {
      testWidgets('mapping step: detected types, value maps for labels and people, confirm, progress, row errors', (tester) async {
        final api = FakeAdminApi();
        await pumpConsole(tester, api, location: '/admin/data', size: size);
        expect(find.byKey(const ValueKey('storage-card')), findsOneWidget);
        expect(find.text('5.0 MB'), findsOneWidget);

        await tapKey(tester, 'import-pick');
        expect(api.calls['upload'], {'fileName': 'jira-export.csv', 'source': 'auto'});
        expect(find.byKey(const ValueKey('import-mapping')), findsOneWidget);
        expect(find.text('Detected: Status'), findsOneWidget);
        expect(find.textContaining('50% match members'), findsOneWidget);

        // Rename a status label and point a name at a member.
        await tapKey(tester, 'import-values-1');
        await tester.enterText(find.byKey(const ValueKey('import-value-1-In Prog')), 'Working on it');
        await tapKey(tester, 'import-values-2');
        await tester.enterText(find.byKey(const ValueKey('import-value-2-J. Smith')), 'jane@plan.gov.et');
        // Skip the due-date column.
        await tapKey(tester, 'import-col-on-3');

        await tapKey(tester, 'import-next');
        expect(find.byKey(const ValueKey('import-confirm')), findsOneWidget);
        expect(find.text('2 columns imported, 1 skipped.'), findsOneWidget);
        await tapKey(tester, 'import-start');

        final body = api.calls['startImport'] as Map<String, dynamic>;
        expect(body['target'], {
          'newBoard': {'name': 'jira-export'},
        });
        expect(body['nameColumn'], 0);
        expect(body['dateOrder'], 'auto');
        expect(body['columns'], [
          {'index': 1, 'action': 'create', 'type': 'status', 'title': 'Status', 'valueMap': {'In Prog': 'Working on it'}},
          {'index': 2, 'action': 'create', 'type': 'people', 'title': 'Assignee', 'valueMap': {'J. Smith': 'jane@plan.gov.et'}},
          {'index': 3, 'action': 'skip'},
        ]);

        await tester.pump(const Duration(milliseconds: 20));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('import-done')), findsOneWidget);
        expect(find.text('Row 3, Assignee: No member matches "Nobody"'), findsOneWidget);
        await tapKey(tester, 'import-open-board');
        expect(find.text('board b-9'), findsOneWidget);
      });
    });

    group('teams ($name)', () {
      testWidgets('lists teams and creates one', (tester) async {
        final api = FakeAdminApi();
        await pumpConsole(tester, api, location: '/admin/teams', size: size);
        expect(find.text('Planning unit'), findsOneWidget);
        expect(find.text('3 members'), findsOneWidget);
        await tapKey(tester, 'admin-team-create');
        await tester.enterText(find.byKey(const ValueKey('team-name')), 'Budget office');
        await tapKey(tester, 'team-create-save');
        expect(api.calls['createTeam'], 'Budget office');
      });
    });
  }

  group('CIDR rules', () {
    test('accepts addresses and blocks like the API', () {
      expect(invalidCidrs(['10.0.0.0/8', '196.188.10.5', '2001:db8::/32', '::1', '::ffff:10.0.0.1']), isEmpty);
      expect(invalidCidrs(['10.0.0.0/33', '300.1.1.1', 'abc', '2001:db8::/129', '1:2:3']), hasLength(5));
    });

    test('matches the admin address', () {
      expect(ipAllowedBy('10.1.2.3', ['10.0.0.0/8']), isTrue);
      expect(ipAllowedBy('11.1.2.3', ['10.0.0.0/8']), isFalse);
      expect(ipAllowedBy('2001:db8::5', ['2001:db8::/32']), isTrue);
      expect(ipAllowedBy('anything', const []), isTrue);
    });
  });
}
