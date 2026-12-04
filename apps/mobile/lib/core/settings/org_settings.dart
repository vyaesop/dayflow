import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';
import '../auth/auth_controller.dart';
import '../offline/offline_providers.dart';

/// Modules an organisation can switch off (`features` in
/// `GET /v1/account/settings`). The server refuses a disabled module with
/// 403 `feature_disabled`; the client hides it.
enum OrgFeature {
  automations('automations'),
  agile('agile'),
  timeTracking('time_tracking'),
  formulas('formulas'),
  publicApi('public_api'),
  webhooks('webhooks'),
  importExport('import_export'),
  sso('sso'),
  maps('maps'),
  forms('forms');

  const OrgFeature(this.key);
  final String key;
}

/// Core nouns an organisation can rename.
const termNouns = ['workspace', 'board', 'group', 'item', 'subitem', 'update'];

/// Locales terminology can be set for (`am` ahead of the Amharic translation).
const termLocales = ['en', 'es', 'zh', 'am'];

class OrgBranding {
  const OrgBranding({
    this.displayName,
    this.logoUrl,
    this.primaryColor,
    this.accentColor,
    this.loginMessage,
  });

  final String? displayName;
  final String? logoUrl;
  final String? primaryColor;
  final String? accentColor;
  final String? loginMessage;

  factory OrgBranding.fromJson(Map<String, dynamic>? json) => OrgBranding(
        displayName: json?['displayName'] as String?,
        logoUrl: json?['logoUrl'] as String?,
        primaryColor: json?['primaryColor'] as String?,
        accentColor: json?['accentColor'] as String?,
        loginMessage: json?['loginMessage'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'displayName': displayName,
        'logoUrl': logoUrl,
        'primaryColor': primaryColor,
        'accentColor': accentColor,
        'loginMessage': loginMessage,
      };

  Color? get primary => parseHexColor(primaryColor);
  Color? get accent => parseHexColor(accentColor);
}

/// `#RRGGBB` → [Color]; null for anything else.
Color? parseHexColor(String? hex) {
  if (hex == null) return null;
  final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(hex.trim());
  return m == null ? null : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}

/// WCAG contrast ratio of [color] against white, as the server checks it.
double contrastWithWhite(Color color) {
  final l = color.computeLuminance();
  return 1.05 / (l + 0.05);
}

/// Locale defaults of the organisation (or, in [OrgSettings.effective], with
/// the user's overrides applied). Stored and exposed only — calendar
/// conversion is built separately.
class OrgLocale {
  const OrgLocale({
    this.defaultLanguage = 'en',
    this.timezone = 'UTC',
    this.calendar = 'gregorian',
    this.weekStart = 'monday',
    this.dateFormat = 'locale',
    this.numberFormat = 'locale',
    this.currency = 'USD',
    this.language,
  });

  final String defaultLanguage;
  final String timezone;
  final String calendar;
  final String weekStart;
  final String dateFormat;
  final String numberFormat;
  final String currency;

  /// Only on `effective`.
  final String? language;

  factory OrgLocale.fromJson(Map<String, dynamic>? json) => OrgLocale(
        defaultLanguage: json?['defaultLanguage'] as String? ?? 'en',
        timezone: json?['timezone'] as String? ?? 'UTC',
        calendar: json?['calendar'] as String? ?? 'gregorian',
        weekStart: json?['weekStart'] as String? ?? 'monday',
        dateFormat: json?['dateFormat'] as String? ?? 'locale',
        numberFormat: json?['numberFormat'] as String? ?? 'locale',
        currency: json?['currency'] as String? ?? 'USD',
        language: json?['language'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'defaultLanguage': defaultLanguage,
        'timezone': timezone,
        'calendar': calendar,
        'weekStart': weekStart,
        'dateFormat': dateFormat,
        'numberFormat': numberFormat,
        'currency': currency,
      };
}

/// Terminology overrides: locale → noun → { singular?, plural? }.
typedef TermOverrides = Map<String, Map<String, ({String? singular, String? plural})>>;

TermOverrides parseTerminology(Object? json) {
  final out = <String, Map<String, ({String? singular, String? plural})>>{};
  if (json is! Map) return out;
  json.forEach((locale, nouns) {
    if (nouns is! Map) return;
    final map = <String, ({String? singular, String? plural})>{};
    nouns.forEach((noun, forms) {
      if (forms is Map) {
        map['$noun'] = (singular: forms['singular'] as String?, plural: forms['plural'] as String?);
      }
    });
    if (map.isNotEmpty) out['$locale'] = map;
  });
  return out;
}

Map<String, dynamic> terminologyToJson(TermOverrides terms) => {
      for (final e in terms.entries)
        e.key: {
          for (final n in e.value.entries)
            n.key: {
              if (n.value.singular != null) 'singular': n.value.singular,
              if (n.value.plural != null) 'plural': n.value.plural,
            },
        },
    };

/// Map tiles of the organisation (`maps` in `GET /v1/account/settings`).
/// Production deployments should point [tileUrl] at a self-hosted tile
/// server so no request leaves the organisation.
class MapSettings {
  const MapSettings({
    this.tileUrl = defaultTileUrl,
    this.tileAttribution = defaultAttribution,
    this.maxZoom = 19,
    this.wmsUrl,
    this.wmsLayers,
  });

  static const defaultTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const defaultAttribution = '© OpenStreetMap contributors';

  /// XYZ template with `{z}`, `{x}`, `{y}`.
  final String tileUrl;
  final String tileAttribution;
  final int maxZoom;

  /// Optional WMS overlay (base URL and comma-separated layer names).
  final String? wmsUrl;
  final String? wmsLayers;

  bool get hasWms => (wmsUrl ?? '').trim().isNotEmpty && (wmsLayers ?? '').trim().isNotEmpty;

  List<String> get wmsLayerList => [
        for (final l in (wmsLayers ?? '').split(',')) if (l.trim().isNotEmpty) l.trim(),
      ];

  factory MapSettings.fromJson(Object? json) {
    if (json is! Map) return const MapSettings();
    final tileUrl = json['tileUrl'];
    final attribution = json['tileAttribution'];
    final maxZoom = json['maxZoom'];
    return MapSettings(
      tileUrl: tileUrl is String && tileUrl.trim().isNotEmpty ? tileUrl : defaultTileUrl,
      tileAttribution: attribution is String ? attribution : defaultAttribution,
      maxZoom: maxZoom is num ? maxZoom.toInt().clamp(1, 22) : 19,
      wmsUrl: json['wmsUrl'] as String?,
      // A comma-separated string; a list is tolerated too.
      wmsLayers: switch (json['wmsLayers']) {
        final String s => s,
        final List<dynamic> l => l.join(','),
        _ => null,
      },
    );
  }
}

/// `GET /v1/account/settings`, resolved for the signed-in user.
class OrgSettings {
  const OrgSettings({
    this.accountId = '',
    this.branding = const OrgBranding(),
    this.terminology = const {},
    this.locale = const OrgLocale(),
    this.effective = const OrgLocale(),
    this.features = const {},
    this.userTimezone,
    this.userCalendar,
    this.canEdit = false,
    this.maps = const MapSettings(),
  });

  final String accountId;
  final OrgBranding branding;
  final TermOverrides terminology;
  final OrgLocale locale;
  final OrgLocale effective;
  final Map<String, bool> features;
  final String? userTimezone;
  final String? userCalendar;
  final bool canEdit;
  final MapSettings maps;

  /// Defaults everywhere — what the app uses before (or without) settings.
  static const defaults = OrgSettings();

  bool enabled(OrgFeature feature) => features[feature.key] ?? true;

  factory OrgSettings.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>?;
    final rawFeatures = json['features'];
    return OrgSettings(
      accountId: (json['account'] as Map<String, dynamic>?)?['id'] as String? ?? '',
      branding: OrgBranding.fromJson(json['branding'] as Map<String, dynamic>?),
      terminology: parseTerminology(json['terminology']),
      locale: OrgLocale.fromJson(json['locale'] as Map<String, dynamic>?),
      effective: OrgLocale.fromJson(json['effective'] as Map<String, dynamic>?),
      features: rawFeatures is Map ? {for (final e in rawFeatures.entries) '${e.key}': e.value == true} : const {},
      userTimezone: user?['timezone'] as String?,
      userCalendar: user?['calendarDisplay'] as String?,
      canEdit: json['canEdit'] == true,
      maps: MapSettings.fromJson(json['maps']),
    );
  }
}

// ----------------------------------------------------------------- providers

const _brandingKey = 'dayflow.branding';

/// Loads the settings; a provider so tests can stub the network.
final orgSettingsLoaderProvider = Provider<Future<OrgSettings> Function()>(
  (ref) => () async => OrgSettings.fromJson(await ApiClient.instance.get('/account/settings')),
);

/// The signed-in organisation's settings, loaded at session start and on
/// account switch. Null while signed out. A failed load falls back to
/// defaults (the app keeps working with stock branding and nouns).
final orgSettingsProvider = FutureProvider<OrgSettings?>((ref) async {
  final key = ref.watch(authControllerProvider.select((s) => s is SignedIn ? '${s.me.account.id}|${s.me.id}' : null));
  if (key == null) return null;
  refreshWhenRevalidated(ref, '/account/settings');
  try {
    final settings = await ref.read(orgSettingsLoaderProvider)();
    _cacheBranding(settings.branding);
    return settings;
  } catch (_) {
    return OrgSettings.defaults;
  }
});

/// Branding of the last organisation used on this device, for the login
/// screen (shown before anyone signs in).
final cachedBrandingProvider = FutureProvider<OrgBranding?>((ref) async {
  try {
    final raw = await const FlutterSecureStorage().read(key: _brandingKey);
    if (raw == null) return null;
    return OrgBranding.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
});

Future<void> _cacheBranding(OrgBranding branding) async {
  try {
    await const FlutterSecureStorage().write(key: _brandingKey, value: jsonEncode(branding.toJson()));
  } catch (_) {
    // Storage unavailable (tests, some web contexts): the login screen shows stock branding.
  }
}

/// Sends a settings patch (admins); a provider so tests can capture it.
final orgSettingsSaverProvider = Provider<Future<OrgSettings> Function(Map<String, dynamic> patch)>(
  (ref) => (patch) async => OrgSettings.fromJson(await ApiClient.instance.patch('/account/settings', body: patch)),
);

/// What the login screen shows: a white-label build's organisation
/// (`--dart-define=ORG_SLUG=…`, via the public branding endpoint), else the
/// organisation last used on this device.
final loginBrandingProvider = FutureProvider<OrgBranding?>((ref) async {
  const slug = String.fromEnvironment('ORG_SLUG');
  if (slug.isNotEmpty) {
    try {
      return OrgBranding.fromJson(await ApiClient.instance.get('/public/accounts/$slug/branding'));
    } catch (_) {
      // Offline or unknown slug: fall back to the cached branding.
    }
  }
  return ref.watch(cachedBrandingProvider.future);
});
