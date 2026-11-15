import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';

/// Solution packs (docs/api/solution-packs.md): models and the API calls the
/// admin screen makes. [packsApiProvider] is overridden in widget tests.

int _int(Object? v) => v is num ? v.toInt() : 0;
List<String> _strings(Object? v) => (v as List<dynamic>? ?? const []).map((e) => e.toString()).toList();

/// A gallery card: a built-in pack's manifest and what it contains.
class PackSummary {
  const PackSummary({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.author,
    required this.kind,
    required this.requiredFeatures,
    required this.contents,
    required this.boardNames,
  });

  final String id;
  final String name;
  final String version;
  final String description;
  final String author;

  /// `solution` or `template`.
  final String kind;
  final List<String> requiredFeatures;

  /// workspaces, folders, boards, columns, views, automations, workflows, teams, items.
  final Map<String, int> contents;
  final List<String> boardNames;

  bool get isTemplate => kind == 'template';

  factory PackSummary.fromJson(Map<String, dynamic> json) {
    final contents = json['contents'] as Map<String, dynamic>? ?? const {};
    return PackSummary(
      id: json['id'] as String,
      name: json['name'] as String? ?? json['id'] as String,
      version: json['version'] as String? ?? '',
      description: json['description'] as String? ?? '',
      author: json['author'] as String? ?? '',
      kind: json['kind'] as String? ?? 'solution',
      requiredFeatures: _strings(json['requiredFeatures']),
      contents: {for (final e in contents.entries) if (e.value is num) e.key: _int(e.value)},
      boardNames: _strings(json['boardNames']),
    );
  }
}

class InstalledPack {
  const InstalledPack({
    required this.packId,
    required this.name,
    required this.version,
    required this.installedAt,
    this.latestVersion,
    this.upgradeAvailable = false,
  });

  final String packId;
  final String name;
  final String version;
  final DateTime? installedAt;
  final String? latestVersion;
  final bool upgradeAvailable;

  factory InstalledPack.fromJson(Map<String, dynamic> json) => InstalledPack(
        packId: json['packId'] as String,
        name: json['name'] as String? ?? json['packId'] as String,
        version: json['version'] as String? ?? '',
        installedAt: DateTime.tryParse(json['installedAt'] as String? ?? ''),
        latestVersion: json['latestVersion'] as String?,
        upgradeAvailable: json['upgradeAvailable'] as bool? ?? false,
      );
}

class PackConflict {
  const PackConflict({required this.name, required this.resolution, this.renamedTo});

  final String name;

  /// `fail` or `rename`.
  final String resolution;
  final String? renamedTo;
}

/// The result of a preview (dry run) or an install.
class PackPlan {
  const PackPlan({
    required this.packId,
    required this.name,
    required this.version,
    required this.mode,
    this.installedVersion,
    this.missingFeatures = const [],
    this.conflicts = const [],
    this.workspaces = const [],
    this.boards = const [],
    this.teams = const [],
    this.counts = const {},
    this.settings = const [],
    this.skipped = const [],
    this.installed = false,
  });

  final String packId;
  final String name;
  final String version;

  /// `install` or `upgrade`.
  final String mode;
  final String? installedVersion;
  final List<String> missingFeatures;
  final List<PackConflict> conflicts;
  final List<String> workspaces;
  final List<String> boards;
  final List<String> teams;

  /// folders, columns, groups, views, automations, workflows, items.
  final Map<String, int> counts;
  final List<String> settings;
  final List<String> skipped;
  final bool installed;

  bool get isUpgrade => mode == 'upgrade';
  bool get blocked => missingFeatures.isNotEmpty || conflicts.any((c) => c.resolution == 'fail');
  bool get createsNothing =>
      workspaces.isEmpty && boards.isEmpty && teams.isEmpty && counts.values.every((n) => n == 0) && settings.isEmpty;

  factory PackPlan.fromJson(Map<String, dynamic> json) {
    final create = json['create'] as Map<String, dynamic>? ?? const {};
    List<String> names(String key) =>
        (create[key] as List<dynamic>? ?? const []).map((e) => (e as Map<String, dynamic>)['name'] as String? ?? '').toList();
    return PackPlan(
      packId: json['packId'] as String? ?? '',
      name: json['name'] as String? ?? '',
      version: json['version'] as String? ?? '',
      mode: json['mode'] as String? ?? 'install',
      installedVersion: json['installedVersion'] as String?,
      missingFeatures: _strings(json['missingFeatures']),
      conflicts: (json['conflicts'] as List<dynamic>? ?? const []).map((c) {
        final m = c as Map<String, dynamic>;
        return PackConflict(name: m['name'] as String? ?? '', resolution: m['resolution'] as String? ?? 'fail', renamedTo: m['renamedTo'] as String?);
      }).toList(),
      workspaces: names('workspaces'),
      boards: names('boards'),
      teams: names('teams'),
      counts: {
        for (final k in const ['folders', 'columns', 'groups', 'views', 'automations', 'workflows', 'items']) k: _int(create[k]),
      },
      settings: _strings(create['settings']),
      skipped: _strings(json['skipped']),
      installed: json['installed'] as bool? ?? false,
    );
  }
}

/// What to install: a built-in pack by id, or a pack document (from a file).
class PackSource {
  const PackSource.builtIn(String this.packId) : document = null;
  const PackSource.document(Map<String, dynamic> this.document) : packId = null;

  final String? packId;
  final Map<String, dynamic>? document;

  Map<String, dynamic> body({bool rename = false, bool sampleItems = true}) => {
        'packId': ?packId,
        'pack': ?document,
        if (rename) 'onConflict': 'rename',
        if (!sampleItems) 'includeSampleItems': false,
      };
}

class PacksApi {
  const PacksApi();

  Future<List<PackSummary>> gallery() async =>
      (await ApiClient.instance.getList('/packs')).map((p) => PackSummary.fromJson(p as Map<String, dynamic>)).toList();

  Future<List<InstalledPack>> installed() async =>
      (await ApiClient.instance.getList('/packs/installed')).map((p) => InstalledPack.fromJson(p as Map<String, dynamic>)).toList();

  Future<PackPlan> preview(Map<String, dynamic> body) async => PackPlan.fromJson(await ApiClient.instance.post('/packs/preview', body: body));

  Future<PackPlan> install(Map<String, dynamic> body) async => PackPlan.fromJson(await ApiClient.instance.post('/packs/install', body: body));

  /// The pack document for the selection.
  Future<Map<String, dynamic>> export(Map<String, dynamic> body) => ApiClient.instance.post('/packs/export', body: body);
}

final packsApiProvider = Provider<PacksApi>((ref) => const PacksApi());

final packGalleryProvider = FutureProvider.autoDispose<List<PackSummary>>((ref) => ref.watch(packsApiProvider).gallery());

final installedPacksProvider = FutureProvider.autoDispose<List<InstalledPack>>((ref) => ref.watch(packsApiProvider).installed());

enum PackSaveOutcome { saved, copied, cancelled }

/// Saves an exported pack file where the platform can (a save dialog);
/// otherwise copies the JSON to the clipboard. Overridden in widget tests.
final packFileSaverProvider = Provider<Future<PackSaveOutcome> Function(String fileName, String json)>((ref) => (fileName, json) async {
      try {
        final path = await FilePicker.platform.saveFile(
          fileName: fileName,
          bytes: utf8.encode(json),
          type: FileType.custom,
          allowedExtensions: const ['json'],
        );
        return path == null ? PackSaveOutcome.cancelled : PackSaveOutcome.saved;
      } catch (_) {
        await Clipboard.setData(ClipboardData(text: json));
        return PackSaveOutcome.copied;
      }
    });
