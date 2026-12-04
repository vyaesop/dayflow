import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';

/// Admin console data layer: models for the identity/security and developer
/// platform endpoints (docs/api/security.md, docs/api/platform.md,
/// docs/api/teams-permissions.md) and [AdminApi], which widget tests replace
/// through [adminApiProvider].

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
int _int(Object? v) => v is num ? v.toInt() : 0;
List<String> _strings(Object? v) => (v as List<dynamic>? ?? const []).map((e) => '$e').toList();
Map<String, dynamic> _map(Object? v) => v is Map<String, dynamic> ? v : const {};

// ------------------------------------------------------------------ members

class AdminMember {
  const AdminMember({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.role,
    required this.status,
    this.isYou = false,
    this.avatarUrl,
    this.lastActiveAt,
    this.twoFactor = false,
  });

  final String userId;
  final String fullName;
  final String email;
  final String role;
  final String status;
  final bool isYou;
  final String? avatarUrl;
  final DateTime? lastActiveAt;
  final bool twoFactor;

  bool get active => status == 'active';

  factory AdminMember.fromJson(Map<String, dynamic> json) => AdminMember(
        userId: json['userId'] as String,
        fullName: json['fullName'] as String? ?? json['email'] as String? ?? '',
        email: json['email'] as String? ?? '',
        role: json['role'] as String? ?? 'member',
        status: json['status'] as String? ?? 'active',
        isYou: json['isYou'] as bool? ?? false,
        avatarUrl: resolveMediaUrl(json['avatarUrl'] as String?),
        lastActiveAt: _date(json['lastActiveAt']),
        twoFactor: json['twoFactor'] as bool? ?? false,
      );
}

class AdminDirectory {
  const AdminDirectory({required this.members, required this.invitations});

  final List<AdminMember> members;
  final List<PendingInvite> invitations;

  factory AdminDirectory.fromJson(Map<String, dynamic> json) => AdminDirectory(
        members: (json['members'] as List<dynamic>? ?? const []).map((m) => AdminMember.fromJson(m as Map<String, dynamic>)).toList(),
        invitations:
            (json['invitations'] as List<dynamic>? ?? const []).map((m) => PendingInvite.fromJson(m as Map<String, dynamic>)).toList(),
      );
}

// -------------------------------------------------------------------- teams

class TeamSummary {
  const TeamSummary({
    required this.id,
    required this.name,
    this.description,
    this.color,
    this.memberCount = 0,
    this.myRole,
    this.canManage = false,
  });

  final String id;
  final String name;
  final String? description;
  final String? color;
  final int memberCount;
  final String? myRole;
  final bool canManage;

  factory TeamSummary.fromJson(Map<String, dynamic> json) => TeamSummary(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        description: json['description'] as String?,
        color: json['color'] as String?,
        memberCount: _int(json['memberCount']),
        myRole: json['myRole'] as String?,
        canManage: json['canManage'] as bool? ?? false,
      );
}

class TeamMember {
  const TeamMember({required this.userId, required this.fullName, required this.email, required this.role, this.avatarUrl});

  final String userId;
  final String fullName;
  final String email;

  /// `owner` or `member`.
  final String role;
  final String? avatarUrl;

  factory TeamMember.fromJson(Map<String, dynamic> json) => TeamMember(
        userId: json['userId'] as String,
        fullName: json['fullName'] as String? ?? json['email'] as String? ?? '',
        email: json['email'] as String? ?? '',
        role: json['role'] as String? ?? 'member',
        avatarUrl: resolveMediaUrl(json['avatarUrl'] as String?),
      );
}

class TeamDetail {
  const TeamDetail({required this.summary, required this.members});

  final TeamSummary summary;
  final List<TeamMember> members;

  factory TeamDetail.fromJson(Map<String, dynamic> json) => TeamDetail(
        summary: TeamSummary.fromJson(json),
        members: (json['members'] as List<dynamic>? ?? const []).map((m) => TeamMember.fromJson(m as Map<String, dynamic>)).toList(),
      );
}

// ----------------------------------------------------------------- sessions

class SessionInfo {
  const SessionInfo({
    required this.id,
    required this.current,
    required this.authMethod,
    required this.mfa,
    required this.createdAt,
    required this.lastUsedAt,
    this.userAgent,
    this.ip,
    this.userId,
    this.fullName,
    this.email,
  });

  final String id;
  final bool current;
  final String authMethod;
  final bool mfa;
  final String? userAgent;
  final String? ip;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;

  /// Admin view only.
  final String? userId;
  final String? fullName;
  final String? email;

  factory SessionInfo.fromJson(Map<String, dynamic> json) => SessionInfo(
        id: json['id'] as String,
        current: json['current'] as bool? ?? false,
        authMethod: json['authMethod'] as String? ?? 'legacy',
        mfa: json['mfa'] as bool? ?? false,
        userAgent: json['userAgent'] as String?,
        ip: json['ip'] as String?,
        createdAt: _date(json['createdAt']),
        lastUsedAt: _date(json['lastUsedAt']),
        userId: json['userId'] as String?,
        fullName: json['fullName'] as String?,
        email: json['email'] as String?,
      );
}

/// "Chrome on Windows" from a user agent; falls back to the raw string.
String describeUserAgent(String? ua) {
  if (ua == null || ua.trim().isEmpty) return '';
  final browser = ua.contains('Edg/')
      ? 'Edge'
      : ua.contains('Chrome/')
          ? 'Chrome'
          : ua.contains('Firefox/')
              ? 'Firefox'
              : ua.contains('Safari/')
                  ? 'Safari'
                  : ua.startsWith('Dart/') || ua.contains('dart:io')
                      ? 'Dayflow app'
                      : null;
  final os = ua.contains('Windows')
      ? 'Windows'
      : ua.contains('Android')
          ? 'Android'
          : ua.contains('iPhone') || ua.contains('iPad')
              ? 'iOS'
              : ua.contains('Mac OS')
                  ? 'macOS'
                  : ua.contains('Linux')
                      ? 'Linux'
                      : null;
  if (browser == null && os == null) return ua.length > 60 ? '${ua.substring(0, 57)}…' : ua;
  return [browser, os].whereType<String>().join(' · ');
}

// ------------------------------------------------------------------- policy

class SecurityPolicy {
  const SecurityPolicy({
    required this.require2fa,
    required this.ipAllowlist,
    this.yourIp,
    this.updatedAt,
    this.passwordMinLength,
    this.passwordHistoryCount,
    this.passwordBreachCheck,
  });

  final bool require2fa;
  final List<String> ipAllowlist;
  final String? yourIp;
  final DateTime? updatedAt;
  final int? passwordMinLength;
  final int? passwordHistoryCount;
  final bool? passwordBreachCheck;

  factory SecurityPolicy.fromJson(Map<String, dynamic> json) {
    final pw = json['passwordPolicy'] as Map<String, dynamic>?;
    return SecurityPolicy(
      require2fa: json['require2fa'] as bool? ?? false,
      ipAllowlist: _strings(json['ipAllowlist']),
      yourIp: json['yourIp'] as String?,
      updatedAt: _date(json['updatedAt']),
      passwordMinLength: pw == null ? null : _int(pw['minLength']),
      passwordHistoryCount: pw == null ? null : _int(pw['historyCount']),
      passwordBreachCheck: pw?['breachCheck'] as bool?,
    );
  }
}

// ---------------------------------------------------------------------- SSO

class SsoDomain {
  const SsoDomain({
    required this.id,
    required this.domain,
    required this.verified,
    required this.txtRecordName,
    required this.txtRecordValue,
    this.verifiedAt,
    this.lastCheckedAt,
  });

  final String id;
  final String domain;
  final bool verified;
  final String txtRecordName;
  final String txtRecordValue;
  final DateTime? verifiedAt;
  final DateTime? lastCheckedAt;

  factory SsoDomain.fromJson(Map<String, dynamic> json) => SsoDomain(
        id: json['id'] as String,
        domain: json['domain'] as String? ?? '',
        verified: json['verified'] as bool? ?? false,
        txtRecordName: json['txtRecordName'] as String? ?? '',
        txtRecordValue: json['txtRecordValue'] as String? ?? '',
        verifiedAt: _date(json['verifiedAt']),
        lastCheckedAt: _date(json['lastCheckedAt']),
      );
}

class SsoCertificate {
  const SsoCertificate({required this.subject, required this.fingerprint256, this.notAfter});

  final String subject;
  final String fingerprint256;
  final DateTime? notAfter;
}

class SsoConfig {
  const SsoConfig({
    this.configured = false,
    this.protocol,
    this.enabled = false,
    this.enforce = false,
    this.jitProvisioning = false,
    this.defaultRole = 'member',
    this.oidcIssuer,
    this.oidcClientId,
    this.oidcHasClientSecret = false,
    this.oidcScopes,
    this.oidcRedirectUri,
    this.samlMetadataUrl,
    this.samlIdpEntityId,
    this.samlSsoUrl,
    this.samlCertificates = const [],
    this.samlSpEntityId,
    this.samlAcsUrl,
    this.samlSpMetadataUrl,
    this.domains = const [],
  });

  final bool configured;

  /// `oidc` | `saml` | null.
  final String? protocol;
  final bool enabled;
  final bool enforce;
  final bool jitProvisioning;
  final String defaultRole;
  final String? oidcIssuer;
  final String? oidcClientId;
  final bool oidcHasClientSecret;
  final String? oidcScopes;
  final String? oidcRedirectUri;
  final String? samlMetadataUrl;
  final String? samlIdpEntityId;
  final String? samlSsoUrl;
  final List<SsoCertificate> samlCertificates;
  final String? samlSpEntityId;
  final String? samlAcsUrl;
  final String? samlSpMetadataUrl;
  final List<SsoDomain> domains;

  bool get hasVerifiedDomain => domains.any((d) => d.verified);

  factory SsoConfig.fromJson(Map<String, dynamic> json) {
    final oidc = _map(json['oidc']);
    final saml = _map(json['saml']);
    final scopes = oidc['scopes'];
    return SsoConfig(
      configured: json['configured'] as bool? ?? false,
      protocol: json['protocol'] as String?,
      enabled: json['enabled'] as bool? ?? false,
      enforce: json['enforce'] as bool? ?? false,
      jitProvisioning: json['jitProvisioning'] as bool? ?? false,
      defaultRole: json['defaultRole'] as String? ?? 'member',
      oidcIssuer: oidc['issuer'] as String?,
      oidcClientId: oidc['clientId'] as String?,
      oidcHasClientSecret: oidc['hasClientSecret'] as bool? ?? false,
      oidcScopes: scopes is List ? scopes.join(' ') : scopes as String?,
      oidcRedirectUri: oidc['redirectUri'] as String?,
      samlMetadataUrl: saml['metadataUrl'] as String?,
      samlIdpEntityId: saml['idpEntityId'] as String?,
      samlSsoUrl: saml['ssoUrl'] as String?,
      samlCertificates: (saml['certificates'] as List<dynamic>? ?? const []).map((c) {
        final m = c as Map<String, dynamic>;
        return SsoCertificate(
          subject: m['subject'] as String? ?? '',
          fingerprint256: m['fingerprint256'] as String? ?? '',
          notAfter: _date(m['notAfter']),
        );
      }).toList(),
      samlSpEntityId: saml['spEntityId'] as String?,
      samlAcsUrl: saml['acsUrl'] as String?,
      samlSpMetadataUrl: saml['spMetadataUrl'] as String?,
      domains: (json['domains'] as List<dynamic>? ?? const []).map((d) => SsoDomain.fromJson(d as Map<String, dynamic>)).toList(),
    );
  }
}

class ScimStatus {
  const ScimStatus({required this.baseUrl, this.active = false, this.hint, this.createdAt, this.lastUsedAt});

  final String baseUrl;
  final bool active;
  final String? hint;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;

  factory ScimStatus.fromJson(Map<String, dynamic> json) => ScimStatus(
        baseUrl: json['baseUrl'] as String? ?? '',
        active: json['active'] as bool? ?? false,
        hint: json['hint'] as String?,
        createdAt: _date(json['createdAt']),
        lastUsedAt: _date(json['lastUsedAt']),
      );
}

// -------------------------------------------------------------------- audit

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.action,
    required this.actorType,
    required this.createdAt,
    this.actorUserId,
    this.targetType,
    this.targetId,
    this.ip,
    this.userAgent,
    this.requestId,
    this.metadata = const {},
  });

  final int id;
  final String action;
  final String actorType;
  final String? actorUserId;
  final String? targetType;
  final String? targetId;
  final String? ip;
  final String? userAgent;
  final String? requestId;
  final Map<String, dynamic> metadata;
  final DateTime? createdAt;

  factory AuditEntry.fromJson(Map<String, dynamic> json) => AuditEntry(
        id: _int(json['id']),
        action: json['action'] as String? ?? '',
        actorType: json['actorType'] as String? ?? 'user',
        actorUserId: json['actorUserId'] as String?,
        targetType: json['targetType'] as String?,
        targetId: json['targetId'] as String?,
        ip: json['ip'] as String?,
        userAgent: json['userAgent'] as String?,
        requestId: json['requestId'] as String?,
        metadata: _map(json['metadata']),
        createdAt: _date(json['createdAt']),
      );
}

class AuditFilter {
  const AuditFilter({this.actorUserId, this.action, this.from, this.to});

  final String? actorUserId;

  /// Comma list; `auth.*` matches a prefix.
  final String? action;

  /// Inclusive local days.
  final DateTime? from;
  final DateTime? to;

  bool get isEmpty => actorUserId == null && (action ?? '').isEmpty && from == null && to == null;

  AuditFilter copyWith({String? Function()? actorUserId, String? Function()? action, DateTime? Function()? from, DateTime? Function()? to}) =>
      AuditFilter(
        actorUserId: actorUserId != null ? actorUserId() : this.actorUserId,
        action: action != null ? action() : this.action,
        from: from != null ? from() : this.from,
        to: to != null ? to() : this.to,
      );

  /// Query parameters; the range covers whole local days.
  Map<String, dynamic> query({int? cursor, int limit = 50}) => {
        'actorUserId': ?actorUserId,
        if ((action ?? '').trim().isNotEmpty) 'action': action!.trim(),
        if (from != null) 'from': DateTime(from!.year, from!.month, from!.day).toUtc().toIso8601String(),
        if (to != null) 'to': DateTime(to!.year, to!.month, to!.day, 23, 59, 59, 999).toUtc().toIso8601String(),
        'cursor': ?cursor,
        'limit': limit,
      };

  @override
  bool operator ==(Object other) =>
      other is AuditFilter && other.actorUserId == actorUserId && other.action == action && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(actorUserId, action, from, to);
}

class AuditPage {
  const AuditPage({required this.entries, this.nextCursor});

  final List<AuditEntry> entries;
  final int? nextCursor;

  factory AuditPage.fromJson(Map<String, dynamic> json) => AuditPage(
        entries: (json['entries'] as List<dynamic>? ?? const []).map((e) => AuditEntry.fromJson(e as Map<String, dynamic>)).toList(),
        nextCursor: json['nextCursor'] is num ? (json['nextCursor'] as num).toInt() : int.tryParse('${json['nextCursor'] ?? ''}'),
      );
}

// --------------------------------------------------------------- API tokens

class ApiScopeInfo {
  const ApiScopeInfo({required this.scope, required this.description, this.accountTokensOnly = false});

  final String scope;
  final String description;
  final bool accountTokensOnly;

  factory ApiScopeInfo.fromJson(Map<String, dynamic> json) => ApiScopeInfo(
        scope: json['scope'] as String,
        description: json['description'] as String? ?? '',
        accountTokensOnly: json['accountTokensOnly'] as bool? ?? false,
      );
}

class ApiTokenInfo {
  const ApiTokenInfo({
    required this.id,
    required this.name,
    required this.kind,
    required this.display,
    required this.scopes,
    required this.status,
    this.userName,
    this.expiresAt,
    this.lastUsedAt,
    this.lastUsedIp,
    this.createdAt,
    this.secret,
  });

  final String id;
  final String name;

  /// `personal` | `account`.
  final String kind;
  final String display;
  final List<String> scopes;

  /// `active` | `expired` | `revoked`.
  final String status;
  final String? userName;
  final DateTime? expiresAt;
  final DateTime? lastUsedAt;
  final String? lastUsedIp;
  final DateTime? createdAt;

  /// Only right after creation.
  final String? secret;

  factory ApiTokenInfo.fromJson(Map<String, dynamic> json) => ApiTokenInfo(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        kind: json['kind'] as String? ?? 'personal',
        display: json['display'] as String? ?? '',
        scopes: _strings(json['scopes']),
        status: json['status'] as String? ?? 'active',
        userName: json['userName'] as String?,
        expiresAt: _date(json['expiresAt']),
        lastUsedAt: _date(json['lastUsedAt']),
        lastUsedIp: json['lastUsedIp'] as String?,
        createdAt: _date(json['createdAt']),
        secret: json['token'] as String?,
      );
}

// ----------------------------------------------------------------- webhooks

class WebhookInfo {
  const WebhookInfo({
    required this.id,
    required this.url,
    required this.events,
    required this.enabled,
    required this.scope,
    this.boardId,
    this.description,
    this.disabledReason,
    this.consecutiveFailures = 0,
    this.lastSuccessAt,
    this.lastFailureAt,
    this.secret,
  });

  final String id;
  final String url;
  final List<String> events;
  final bool enabled;

  /// `account` | `board`.
  final String scope;
  final String? boardId;
  final String? description;

  /// `manual` | `failures` | `creator_inactive` | null.
  final String? disabledReason;
  final int consecutiveFailures;
  final DateTime? lastSuccessAt;
  final DateTime? lastFailureAt;

  /// Only right after creation.
  final String? secret;

  bool get autoDisabled => !enabled && (disabledReason == 'failures' || disabledReason == 'creator_inactive');

  factory WebhookInfo.fromJson(Map<String, dynamic> json) => WebhookInfo(
        id: json['id'] as String,
        url: json['url'] as String? ?? '',
        events: _strings(json['events']),
        enabled: json['enabled'] as bool? ?? true,
        scope: json['scope'] as String? ?? (json['boardId'] == null ? 'account' : 'board'),
        boardId: json['boardId'] as String?,
        description: json['description'] as String?,
        disabledReason: json['disabledReason'] as String?,
        consecutiveFailures: _int(json['consecutiveFailures']),
        lastSuccessAt: _date(json['lastSuccessAt']),
        lastFailureAt: _date(json['lastFailureAt']),
        secret: json['secret'] as String?,
      );
}

class WebhookDelivery {
  const WebhookDelivery({
    required this.id,
    required this.eventType,
    required this.status,
    this.attempts = 0,
    this.lastStatusCode,
    this.lastLatencyMs,
    this.lastError,
    this.isTest = false,
    this.createdAt,
  });

  final String id;
  final String eventType;

  /// `pending` | `succeeded` | `failed` | `skipped`.
  final String status;
  final int attempts;
  final int? lastStatusCode;
  final int? lastLatencyMs;
  final String? lastError;
  final bool isTest;
  final DateTime? createdAt;

  factory WebhookDelivery.fromJson(Map<String, dynamic> json) => WebhookDelivery(
        id: '${json['id']}',
        eventType: json['eventType'] as String? ?? '',
        status: json['status'] as String? ?? 'pending',
        attempts: _int(json['attempts']),
        lastStatusCode: json['lastStatusCode'] is num ? (json['lastStatusCode'] as num).toInt() : null,
        lastLatencyMs: json['lastLatencyMs'] is num ? (json['lastLatencyMs'] as num).toInt() : null,
        lastError: json['lastError'] as String?,
        isTest: json['isTest'] as bool? ?? false,
        createdAt: _date(json['createdAt']),
      );
}

// ----------------------------------------------------------- import / export

/// Types the importer can create (docs/api/platform.md §3).
const importableTypes = [
  'text',
  'long_text',
  'number',
  'status',
  'dropdown',
  'tags',
  'people',
  'date',
  'timeline',
  'checkbox',
  'email',
  'phone',
  'link',
  'location',
  'rating',
];

/// Types whose distinct values the mapping step lets an admin rename/merge.
const valueMappedTypes = {'status', 'dropdown', 'tags', 'people'};

class ImportColumnPreview {
  const ImportColumnPreview({
    required this.index,
    required this.header,
    required this.samples,
    required this.suggestedType,
    this.distinctValues = const [],
    this.distinctCount = 0,
    this.emptyCount = 0,
    this.dateParseRate,
    this.peopleMatchRate,
  });

  final int index;
  final String header;
  final List<String> samples;
  final String suggestedType;
  final List<String> distinctValues;
  final int distinctCount;
  final int emptyCount;
  final double? dateParseRate;
  final double? peopleMatchRate;

  factory ImportColumnPreview.fromJson(Map<String, dynamic> json) => ImportColumnPreview(
        index: _int(json['index']),
        header: json['header'] as String? ?? '',
        samples: _strings(json['samples']),
        suggestedType: json['suggestedType'] as String? ?? 'text',
        distinctValues: _strings(json['distinctValues']),
        distinctCount: _int(json['distinctCount']),
        emptyCount: _int(json['emptyCount']),
        dateParseRate: (json['dateParseRate'] as num?)?.toDouble(),
        peopleMatchRate: (json['peopleMatchRate'] as num?)?.toDouble(),
      );
}

/// One editable column row of the mapping step.
class ImportColumnMapping {
  ImportColumnMapping({required this.index, required this.action, this.type, this.title, Map<String, String>? valueMap, this.extra = const {}})
      : valueMap = valueMap ?? {};

  final int index;

  /// `create` | `skip` (mapping onto existing columns stays as suggested).
  String action;
  String? type;
  String? title;
  final Map<String, String> valueMap;

  /// Keys of the suggestion the UI does not edit (mergeIndexes, columnId).
  final Map<String, dynamic> extra;

  factory ImportColumnMapping.fromJson(Map<String, dynamic> json) => ImportColumnMapping(
        index: _int(json['index']),
        action: json['action'] as String? ?? 'skip',
        type: json['type'] as String?,
        title: json['title'] as String?,
        valueMap: {for (final e in _map(json['valueMap']).entries) e.key: '${e.value}'},
        extra: {
          for (final e in json.entries)
            if (!const {'index', 'action', 'type', 'title', 'valueMap'}.contains(e.key)) e.key: e.value,
        },
      );

  Map<String, dynamic> toJson() => {
        ...extra,
        'index': index,
        'action': action,
        if (action != 'skip' && type != null) 'type': type,
        if (action != 'skip' && title != null) 'title': title,
        if (action != 'skip' && valueMap.isNotEmpty) 'valueMap': valueMap,
      };
}

class ImportPreview {
  const ImportPreview({
    required this.source,
    required this.headers,
    required this.columns,
    required this.suggestedMapping,
    this.boardName,
    this.sampleRows = const [],
    this.warnings = const [],
  });

  final String source;
  final String? boardName;
  final List<String> headers;
  final List<List<String>> sampleRows;
  final List<ImportColumnPreview> columns;
  final Map<String, dynamic> suggestedMapping;
  final List<String> warnings;

  factory ImportPreview.fromJson(Map<String, dynamic> json) => ImportPreview(
        source: json['source'] as String? ?? 'csv',
        boardName: json['boardName'] as String?,
        headers: _strings(json['headers']),
        sampleRows: (json['sampleRows'] as List<dynamic>? ?? const []).map((r) => _strings(_map(r)['cells'])).toList(),
        columns: (json['columns'] as List<dynamic>? ?? const []).map((c) => ImportColumnPreview.fromJson(c as Map<String, dynamic>)).toList(),
        suggestedMapping: _map(json['suggestedMapping']),
        warnings: _strings(json['warnings']),
      );
}

class ImportRowError {
  const ImportRowError({required this.row, required this.message, this.column});

  final int row;
  final String? column;
  final String message;
}

class ImportJob {
  const ImportJob({
    required this.id,
    required this.status,
    this.fileName,
    this.boardId,
    this.preview,
    this.totalRows = 0,
    this.processedRows = 0,
    this.createdItems = 0,
    this.createdSubitems = 0,
    this.errorCount = 0,
    this.percent = 0,
    this.errors = const [],
    this.failureReason,
  });

  final String id;

  /// `uploaded` | `queued` | `running` | `completed` | `failed`.
  final String status;
  final String? fileName;
  final String? boardId;
  final ImportPreview? preview;
  final int totalRows;
  final int processedRows;
  final int createdItems;
  final int createdSubitems;
  final int errorCount;
  final int percent;
  final List<ImportRowError> errors;
  final String? failureReason;

  bool get running => status == 'queued' || status == 'running';
  bool get finished => status == 'completed' || status == 'failed';

  factory ImportJob.fromJson(Map<String, dynamic> json) {
    final progress = _map(json['progress']);
    final preview = json['preview'];
    return ImportJob(
      id: json['id'] as String,
      status: json['status'] as String? ?? 'uploaded',
      fileName: json['fileName'] as String?,
      boardId: json['boardId'] as String?,
      preview: preview is Map<String, dynamic> ? ImportPreview.fromJson(preview) : null,
      totalRows: _int(progress['totalRows']),
      processedRows: _int(progress['processedRows']),
      createdItems: _int(progress['createdItems']),
      createdSubitems: _int(progress['createdSubitems']),
      errorCount: _int(progress['errorCount']),
      percent: _int(progress['percent']),
      errors: (json['errors'] as List<dynamic>? ?? const []).map((e) {
        final m = e as Map<String, dynamic>;
        return ImportRowError(row: _int(m['row']), column: m['column'] as String?, message: m['message'] as String? ?? '');
      }).toList(),
      failureReason: json['failureReason'] as String?,
    );
  }
}

class ExportJob {
  const ExportJob({required this.id, required this.status, this.fileName, this.sizeBytes, this.itemCount, this.failureReason, this.expiresAt});

  final String id;
  final String status;
  final String? fileName;
  final int? sizeBytes;
  final int? itemCount;
  final String? failureReason;
  final DateTime? expiresAt;

  bool get running => status == 'queued' || status == 'running';

  factory ExportJob.fromJson(Map<String, dynamic> json) => ExportJob(
        id: json['id'] as String,
        status: json['status'] as String? ?? 'queued',
        fileName: json['fileName'] as String?,
        sizeBytes: json['sizeBytes'] is num ? (json['sizeBytes'] as num).toInt() : null,
        itemCount: json['itemCount'] is num ? (json['itemCount'] as num).toInt() : null,
        failureReason: json['failureReason'] as String?,
        expiresAt: _date(json['expiresAt']),
      );
}

class StorageUsage {
  const StorageUsage({this.files = 0, this.versions = 0, this.storedBytes = 0, this.versionBytes = 0});

  final int files;
  final int versions;
  final int storedBytes;
  final int versionBytes;

  factory StorageUsage.fromJson(Map<String, dynamic> json) => StorageUsage(
        files: _int(json['files']),
        versions: _int(json['versions']),
        storedBytes: _int(json['storedBytes']),
        versionBytes: _int(json['versionBytes']),
      );
}

// ----------------------------------------------------------------------- API

/// Every admin console call. Widget tests subclass it.
class AdminApi {
  const AdminApi();

  ApiClient get _api => ApiClient.instance;

  // Members & teams
  Future<AdminDirectory> directory() async => AdminDirectory.fromJson(await _api.get('/members'));
  Future<void> changeRole(String userId, String role) => _api.patch('/members/$userId', body: {'role': role});
  Future<void> deactivate(String userId) => _api.post('/members/$userId/deactivate');
  Future<void> reactivate(String userId) => _api.post('/members/$userId/reactivate');
  Future<void> removeMember(String userId) => _api.delete('/members/$userId');
  Future<void> revokeInvite(String invitationId) => _api.delete('/invitations/$invitationId');
  Future<int> revokeMemberSessions(String userId) async =>
      _int((await _api.post('/admin/members/$userId/sessions/revoke'))['revoked']);

  Future<List<TeamSummary>> teams() async =>
      (await _api.getList('/teams')).map((t) => TeamSummary.fromJson(t as Map<String, dynamic>)).toList();
  Future<TeamDetail> team(String id) async => TeamDetail.fromJson(await _api.get('/teams/$id'));
  Future<TeamSummary> createTeam({required String name, String? description, List<String> memberIds = const []}) async =>
      TeamSummary.fromJson(await _api.post('/teams', body: {
        'name': name,
        if ((description ?? '').isNotEmpty) 'description': description,
        if (memberIds.isNotEmpty) 'memberIds': memberIds,
      }));
  Future<void> renameTeam(String id, String name) => _api.patch('/teams/$id', body: {'name': name});
  Future<void> deleteTeam(String id) => _api.delete('/teams/$id');
  Future<void> addTeamMembers(String id, List<String> userIds, {String role = 'member'}) =>
      _api.post('/teams/$id/members', body: {'userIds': userIds, 'role': role});
  Future<void> setTeamRole(String id, String userId, String role) => _api.patch('/teams/$id/members/$userId', body: {'role': role});
  Future<void> removeTeamMember(String id, String userId) => _api.delete('/teams/$id/members/$userId');

  // Security
  Future<SecurityPolicy> policy() async => SecurityPolicy.fromJson(await _api.get('/admin/security/policy'));
  Future<SecurityPolicy> updatePolicy({bool? require2fa, List<String>? ipAllowlist}) async =>
      SecurityPolicy.fromJson(await _api.put('/admin/security/policy', body: {'require2fa': ?require2fa, 'ipAllowlist': ?ipAllowlist}));
  Future<List<SessionInfo>> accountSessions() async =>
      (await _api.getList('/admin/sessions')).map((s) => SessionInfo.fromJson(s as Map<String, dynamic>)).toList();
  Future<void> revokeAccountSession(String id) => _api.delete('/admin/sessions/$id');

  // SSO & SCIM
  Future<SsoConfig> sso() async => SsoConfig.fromJson(await _api.get('/admin/sso'));
  Future<SsoConfig> saveSso(Map<String, dynamic> body) async => SsoConfig.fromJson(await _api.put('/admin/sso', body: body));
  Future<void> deleteSso() => _api.delete('/admin/sso');
  Future<SsoDomain> addDomain(String domain) async => SsoDomain.fromJson(await _api.post('/admin/sso/domains', body: {'domain': domain}));
  Future<SsoDomain> verifyDomain(String id) async => SsoDomain.fromJson(await _api.post('/admin/sso/domains/$id/verify'));
  Future<void> removeDomain(String id) => _api.delete('/admin/sso/domains/$id');
  Future<ScimStatus> scim() async => ScimStatus.fromJson(await _api.get('/admin/scim/token'));

  /// Issues a new SCIM token (revokes the previous one). Returns `(token, status)`.
  Future<({String token, ScimStatus status})> rotateScim() async {
    final json = await _api.post('/admin/scim/token');
    return (token: json['token'] as String? ?? '', status: ScimStatus.fromJson({...json, 'active': true}));
  }

  Future<void> revokeScim() => _api.delete('/admin/scim/token');

  // Audit
  Future<AuditPage> audit(AuditFilter filter, {int? cursor}) async =>
      AuditPage.fromJson(await _api.get('/admin/audit-log', query: filter.query(cursor: cursor)));
  Future<String> auditCsv(AuditFilter filter) {
    final q = filter.query()..remove('limit');
    final query = q.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent('${e.value}')}').join('&');
    return _api.getText('/admin/audit-log/export.csv${query.isEmpty ? '' : '?$query'}');
  }

  // API tokens
  Future<List<ApiScopeInfo>> scopes() async =>
      (await _api.getList('/api-tokens/scopes')).map((s) => ApiScopeInfo.fromJson(s as Map<String, dynamic>)).toList();
  Future<List<ApiTokenInfo>> tokens({bool all = false}) async =>
      (await _api.getList('/api-tokens', query: {if (all) 'all': 'true'})).map((t) => ApiTokenInfo.fromJson(t as Map<String, dynamic>)).toList();
  Future<ApiTokenInfo> createToken({required String name, required List<String> scopes, required String kind, int? expiresInDays}) async =>
      ApiTokenInfo.fromJson(await _api.post('/api-tokens', body: {'name': name, 'scopes': scopes, 'kind': kind, 'expiresInDays': ?expiresInDays}));
  Future<void> revokeToken(String id) => _api.delete('/api-tokens/$id');

  // Webhooks
  Future<List<String>> webhookEventTypes() async => (await _api.getList('/webhooks/event-types')).map((e) => '$e').toList();
  Future<List<WebhookInfo>> webhooks() async =>
      (await _api.getList('/webhooks')).map((w) => WebhookInfo.fromJson(w as Map<String, dynamic>)).toList();
  Future<WebhookInfo> createWebhook({required String url, required List<String> events, String? boardId, String? description}) async =>
      WebhookInfo.fromJson(await _api.post('/webhooks', body: {
        'url': url,
        'events': events,
        'boardId': ?boardId,
        if ((description ?? '').isNotEmpty) 'description': description,
      }));
  Future<WebhookInfo> updateWebhook(String id, Map<String, dynamic> patch) async => WebhookInfo.fromJson(await _api.patch('/webhooks/$id', body: patch));
  Future<void> deleteWebhook(String id) => _api.delete('/webhooks/$id');
  Future<String> rotateWebhookSecret(String id) async => (await _api.post('/webhooks/$id/rotate-secret'))['secret'] as String? ?? '';
  Future<WebhookDelivery> testWebhook(String id) async => WebhookDelivery.fromJson(await _api.post('/webhooks/$id/test'));
  Future<List<WebhookDelivery>> deliveries(String id) async =>
      (await _api.getList('/webhooks/$id/deliveries', query: {'limit': 50})).map((d) => WebhookDelivery.fromJson(d as Map<String, dynamic>)).toList();
  Future<void> redeliver(String id, String deliveryId) => _api.post('/webhooks/$id/deliveries/$deliveryId/redeliver');

  // Import / export
  Future<ImportJob> uploadImport({required List<int> bytes, required String fileName, String source = 'auto'}) async =>
      ImportJob.fromJson(await _api.postMultipart('/imports', bytes: bytes, filename: fileName, fields: {'source': source}));
  Future<ImportJob> startImport(String id, Map<String, dynamic> mapping) async => ImportJob.fromJson(await _api.post('/imports/$id/start', body: mapping));
  Future<ImportJob> importStatus(String id) async => ImportJob.fromJson(await _api.get('/imports/$id'));
  Future<void> discardImport(String id) => _api.delete('/imports/$id');
  Future<ExportJob> startExport(String boardId, {bool includeUpdates = false}) async =>
      ExportJob.fromJson(await _api.post('/boards/$boardId/exports', body: {'includeUpdates': includeUpdates}));
  Future<ExportJob> exportStatus(String id) async => ExportJob.fromJson(await _api.get('/exports/$id'));
  Future<Uint8List> downloadExport(String id) => _api.getBytes('/exports/$id/download');
  Future<StorageUsage> storage() async => StorageUsage.fromJson(await _api.get('/admin/storage-usage'));
}

final adminApiProvider = Provider<AdminApi>((ref) => const AdminApi());

/// How long the import/export screens wait between status polls; tests shorten it.
final adminPollIntervalProvider = Provider<Duration>((ref) => const Duration(seconds: 1));
