import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/settings/org_settings.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_logo.dart';
import '../../ui/widgets/df_misc.dart';
import 'settings_screen.dart' show calendarLabel;

const _languages = ['en', 'es', 'zh', 'am'];
const _weekStarts = ['monday', 'sunday', 'saturday'];
const _dateFormats = ['locale', 'dd/MM/yyyy', 'MM/dd/yyyy', 'yyyy-MM-dd', 'dd.MM.yyyy', 'd MMM yyyy'];
const _numberFormats = ['locale', '1,234.56', '1.234,56', '1 234,56', '1234.56'];

/// Minimum contrast with white text the server enforces (see docs/api/settings.md).
const _minPrimaryContrast = 4.5;
const _minAccentContrast = 3.0;

String _languageLabel(AppLocalizations l10n, String code) => code == 'am' ? l10n.languageAmharic : languageName(l10n, code);

String _featureLabel(AppLocalizations l10n, OrgFeature f) => switch (f) {
      OrgFeature.automations => l10n.orgFeatureAutomations,
      OrgFeature.agile => l10n.orgFeatureAgile,
      OrgFeature.timeTracking => l10n.orgFeatureTimeTracking,
      OrgFeature.formulas => l10n.orgFeatureFormulas,
      OrgFeature.publicApi => l10n.orgFeaturePublicApi,
      OrgFeature.webhooks => l10n.orgFeatureWebhooks,
      OrgFeature.importExport => l10n.orgFeatureImportExport,
      OrgFeature.sso => l10n.orgFeatureSso,
      OrgFeature.maps => l10n.orgFeatureMaps,
      OrgFeature.forms => l10n.orgFeatureForms,
    };

/// Admin screen for the organisation's branding, terminology, locale
/// defaults and feature flags. Members see it read-only.
class OrgSettingsScreen extends ConsumerWidget {
  const OrgSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(orgSettingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.orgSettingsTitle),
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/settings')),
      ),
      body: switch (settings) {
        AsyncData(:final value) => _OrgSettingsForm(
            key: ValueKey(value?.accountId),
            initial: value ?? OrgSettings.defaults,
          ),
        AsyncError() => _OrgSettingsForm(initial: OrgSettings.defaults),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _OrgSettingsForm extends ConsumerStatefulWidget {
  const _OrgSettingsForm({super.key, required this.initial});

  final OrgSettings initial;

  @override
  ConsumerState<_OrgSettingsForm> createState() => _OrgSettingsFormState();
}

class _OrgSettingsFormState extends ConsumerState<_OrgSettingsForm> {
  late OrgSettings _base = widget.initial;
  late final _displayName = TextEditingController(text: _base.branding.displayName ?? '');
  late final _primary = TextEditingController(text: _base.branding.primaryColor ?? '');
  late final _accent = TextEditingController(text: _base.branding.accentColor ?? '');
  late final _loginMessage = TextEditingController(text: _base.branding.loginMessage ?? '');
  late final _timezone = TextEditingController(text: _base.locale.timezone);
  late final _currency = TextEditingController(text: _base.locale.currency);
  late final _tileUrl = TextEditingController(text: _base.maps.tileUrl);
  late final _tileAttribution = TextEditingController(text: _base.maps.tileAttribution);
  late final _wmsUrl = TextEditingController(text: _base.maps.wmsUrl ?? '');
  late final _wmsLayers = TextEditingController(text: _base.maps.wmsLayers ?? '');
  late String _language = _base.locale.defaultLanguage;
  late String _calendar = _base.locale.calendar;
  late String _weekStart = _base.locale.weekStart;
  late String _dateFormat = _base.locale.dateFormat;
  late String _numberFormat = _base.locale.numberFormat;
  late final Map<String, bool> _features = {for (final f in OrgFeature.values) f.key: _base.enabled(f)};
  late String? _logoUrl = _base.branding.logoUrl;

  /// `<locale>.<noun>.<singular|plural>` → controller.
  final _terms = <String, TextEditingController>{};
  String _termLocale = 'en';
  bool _saving = false;

  bool get _canEdit => _base.canEdit;

  @override
  void initState() {
    super.initState();
    for (final loc in termLocales) {
      for (final noun in termNouns) {
        final forms = _base.terminology[loc]?[noun];
        _terms['$loc.$noun.singular'] = TextEditingController(text: forms?.singular ?? '');
        _terms['$loc.$noun.plural'] = TextEditingController(text: forms?.plural ?? '');
      }
    }
    for (final c in [_primary, _accent]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [
      _displayName, _primary, _accent, _loginMessage, _timezone, _currency, //
      _tileUrl, _tileAttribution, _wmsUrl, _wmsLayers, ..._terms.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Null when the field is valid (empty = default).
  String? _colorError(String raw, double min) {
    if (raw.trim().isEmpty) return null;
    final color = parseHexColor(raw);
    if (color == null) return context.l10n.orgColorInvalid;
    final ratio = contrastWithWhite(color);
    return ratio < min ? context.l10n.orgContrastLow(ratio.toStringAsFixed(2), min.toStringAsFixed(1)) : null;
  }

  String? _colorHelper(String raw) {
    final color = parseHexColor(raw);
    return color == null ? null : context.l10n.orgContrastOk(contrastWithWhite(color).toStringAsFixed(2));
  }

  String? _orNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  /// The whole form as a PATCH body: every section, cleared fields as null.
  Map<String, dynamic> buildPatch() {
    final terminology = <String, dynamic>{};
    for (final loc in termLocales) {
      final nouns = <String, dynamic>{};
      for (final noun in termNouns) {
        final s = _orNull(_terms['$loc.$noun.singular']!);
        final p = _orNull(_terms['$loc.$noun.plural']!);
        nouns[noun] = s == null && p == null ? null : {'singular': ?s, 'plural': ?p};
      }
      terminology[loc] = nouns.values.every((v) => v == null) ? null : nouns;
    }
    return {
      'branding': {
        'displayName': _orNull(_displayName),
        'primaryColor': _orNull(_primary),
        'accentColor': _orNull(_accent),
        'loginMessage': _orNull(_loginMessage),
      },
      'terminology': terminology,
      'locale': {
        'defaultLanguage': _language,
        'timezone': _timezone.text.trim().isEmpty ? 'UTC' : _timezone.text.trim(),
        'calendar': _calendar,
        'weekStart': _weekStart,
        'dateFormat': _dateFormat,
        'numberFormat': _numberFormat,
        'currency': _currency.text.trim().toUpperCase(),
      },
      'features': _features,
      // Null resets a key to the server default.
      'maps': {
        'tileUrl': _orNull(_tileUrl),
        'tileAttribution': _orNull(_tileAttribution),
        'wmsUrl': _orNull(_wmsUrl),
        'wmsLayers': _orNull(_wmsLayers),
      },
    };
  }

  Future<void> _save() async {
    if (_colorError(_primary.text, _minPrimaryContrast) != null || _colorError(_accent.text, _minAccentContrast) != null) return;
    final l10n = context.l10n;
    setState(() => _saving = true);
    try {
      _base = await ref.read(orgSettingsSaverProvider)(buildPatch());
      ref.invalidate(orgSettingsProvider);
      if (mounted) showDfToast(context, l10n.orgSaved);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _uploadLogo() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    final file = picked?.files.firstOrNull;
    if (file == null || file.bytes == null || !mounted) return;
    setState(() => _saving = true);
    try {
      final json = await ApiClient.instance.postMultipart('/account/settings/logo', bytes: file.bytes!, filename: file.name);
      setState(() => _logoUrl = OrgSettings.fromJson(json).branding.logoUrl);
      ref.invalidate(orgSettingsProvider);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _removeLogo() async {
    setState(() => _saving = true);
    try {
      await ApiClient.instance.delete('/account/settings/logo');
      setState(() => _logoUrl = null);
      ref.invalidate(orgSettingsProvider);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;

    Widget section(String title, List<Widget> children, {String? hint}) => Padding(
          padding: const EdgeInsets.only(bottom: DfSpacing.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: text.labelMedium),
            const SizedBox(height: DfSpacing.xs),
            DfCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (hint != null) ...[Text(hint, style: text.bodySmall), const SizedBox(height: DfSpacing.sm)],
                for (final (i, child) in children.indexed) ...[
                  if (i > 0) const SizedBox(height: DfSpacing.sm),
                  child,
                ],
              ]),
            ),
          ]),
        );

    Widget field(String key, TextEditingController c, String label, {String? hint, String? error, String? helper, int maxLines = 1}) =>
        TextField(
          key: ValueKey(key),
          controller: c,
          enabled: _canEdit,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label, hintText: hint, errorText: error, helperText: error == null ? helper : null),
        );

    Widget dropdown(String key, String label, String value, List<String> options, String Function(String) labelOf, ValueChanged<String> onChanged) =>
        DropdownButtonFormField<String>(
          key: ValueKey(key),
          initialValue: options.contains(value) ? value : options.first,
          decoration: InputDecoration(labelText: label),
          items: [for (final o in options) DropdownMenuItem(value: o, child: Text(labelOf(o)))],
          onChanged: _canEdit ? (v) => setState(() => onChanged(v!)) : null,
        );

    final termL10n = lookupAppLocalizations(Locale(_termLocale == 'am' ? 'en' : _termLocale));
    final defaults = Terms.resolve(termL10n, _termLocale, null);

    return DfMaxWidth(
      child: ListView(
        padding: const EdgeInsets.all(DfSpacing.md),
        children: [
          if (!_canEdit)
            Padding(
              padding: const EdgeInsets.only(bottom: DfSpacing.md),
              child: Text(l10n.orgReadOnly, key: const ValueKey('org-read-only'), style: text.bodySmall),
            ),
          section(l10n.orgBranding, [
            field('org-displayName', _displayName, l10n.orgDisplayName),
            Row(children: [
              DfOrgLogo(logoUrl: _logoUrl, size: 48),
              const SizedBox(width: DfSpacing.sm),
              if (_canEdit) ...[
                TextButton(key: const ValueKey('org-logo-upload'), onPressed: _saving ? null : _uploadLogo, child: Text(l10n.orgLogoUpload)),
                if (_logoUrl != null)
                  TextButton(onPressed: _saving ? null : _removeLogo, child: Text(l10n.orgLogoRemove)),
              ] else
                Text(l10n.orgLogo, style: text.bodySmall),
            ]),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: field('org-primary', _primary, l10n.orgPrimaryColor,
                    hint: l10n.orgColorHint, error: _colorError(_primary.text, _minPrimaryContrast), helper: _colorHelper(_primary.text)),
              ),
              const SizedBox(width: DfSpacing.sm),
              _Swatch(color: parseHexColor(_primary.text) ?? DfColors.primary),
            ]),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: field('org-accent', _accent, l10n.orgAccentColor,
                    hint: l10n.orgColorHint, error: _colorError(_accent.text, _minAccentContrast)),
              ),
              const SizedBox(width: DfSpacing.sm),
              _Swatch(color: parseHexColor(_accent.text) ?? DfColors.surfaceAlt),
            ]),
            field('org-loginMessage', _loginMessage, l10n.orgLoginMessage, maxLines: 3),
          ]),
          section(l10n.orgTerminology, hint: l10n.orgTerminologyHint, [
            dropdown('org-term-locale', l10n.orgTerminologyLanguage, _termLocale, termLocales, (c) => _languageLabel(l10n, c),
                (v) => _termLocale = v),
            for (final noun in termNouns)
              Row(key: ValueKey('org-term-row-$noun'), children: [
                Expanded(
                  child: field('org-term-$_termLocale-$noun-singular', _terms['$_termLocale.$noun.singular']!, l10n.orgSingular,
                      hint: defaults.byKey(noun).oneCap),
                ),
                const SizedBox(width: DfSpacing.sm),
                Expanded(
                  child: field('org-term-$_termLocale-$noun-plural', _terms['$_termLocale.$noun.plural']!, l10n.orgPlural,
                      hint: defaults.byKey(noun).manyCap),
                ),
              ]),
          ]),
          section(l10n.orgLocale, [
            dropdown('org-language', l10n.orgDefaultLanguage, _language, _languages, (c) => _languageLabel(l10n, c), (v) => _language = v),
            field('org-timezone', _timezone, l10n.orgTimezone, hint: l10n.orgTimezoneHint),
            dropdown('org-calendar', l10n.orgCalendar, _calendar, const ['gregorian', 'ethiopian', 'both'], (c) => calendarLabel(l10n, c),
                (v) => _calendar = v),
            dropdown('org-week-start', l10n.orgWeekStart, _weekStart, _weekStarts, (c) => switch (c) {
                  'sunday' => l10n.orgWeekSunday,
                  'saturday' => l10n.orgWeekSaturday,
                  _ => l10n.orgWeekMonday,
                }, (v) => _weekStart = v),
            dropdown('org-date-format', l10n.orgDateFormat, _dateFormat, _dateFormats, (c) => c == 'locale' ? l10n.orgFormatLocale : c,
                (v) => _dateFormat = v),
            dropdown('org-number-format', l10n.orgNumberFormat, _numberFormat, _numberFormats,
                (c) => c == 'locale' ? l10n.orgFormatLocale : c, (v) => _numberFormat = v),
            field('org-currency', _currency, l10n.orgCurrency, hint: l10n.orgCurrencyHint),
          ]),
          section(l10n.orgMaps, hint: l10n.orgMapsHint, [
            field('org-maps-tileUrl', _tileUrl, l10n.orgMapsTileUrl, hint: MapSettings.defaultTileUrl),
            field('org-maps-attribution', _tileAttribution, l10n.orgMapsAttribution, hint: MapSettings.defaultAttribution),
            field('org-maps-wmsUrl', _wmsUrl, l10n.orgMapsWmsUrl, hint: 'https://example.org/geoserver/wms'),
            field('org-maps-wmsLayers', _wmsLayers, l10n.orgMapsWmsLayers, hint: l10n.orgMapsWmsLayersHint),
          ]),
          section(l10n.orgFeatures, hint: l10n.orgFeaturesHint, [
            for (final f in OrgFeature.values)
              SwitchListTile(
                key: ValueKey('org-feature-${f.key}'),
                contentPadding: EdgeInsets.zero,
                title: Text(_featureLabel(l10n, f)),
                value: _features[f.key] ?? true,
                onChanged: _canEdit ? (v) => setState(() => _features[f.key] = v) : null,
              ),
          ]),
          if (_canEdit)
            DfButton(key: const ValueKey('org-save'), label: l10n.orgSave, loading: _saving, onPressed: _saving ? null : _save),
          const SizedBox(height: DfSpacing.xl),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        margin: const EdgeInsets.only(top: 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(DfRadius.sm),
          border: Border.all(color: DfColors.border),
        ),
      );
}
