import 'package:dayflow/core/api/api_client.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/settings/org_settings.dart';
import 'package:dayflow/features/item/file_versions_sheet.dart';
import 'package:dayflow/features/item/item_repository.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/l10n/terminology.dart';
import 'package:dayflow/ui/widgets/df_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fileJson({int version = 2, Map<String, dynamic>? lock}) => {
      'id': 'f1',
      'fileName': 'site-plan.pdf',
      'mimeType': 'application/pdf',
      'sizeBytes': 2048,
      'isImage': false,
      'url': '/v1/files/f1/content?v=$version',
      'uploadedByName': 'Alex Smith',
      'createdAt': '2026-11-01T10:00:00Z',
      'versionNumber': version,
      'currentVersionId': 'v$version',
      'lock': lock,
    };

Map<String, dynamic> _versionJson(int n, {bool current = false, String? note, int? restoredFrom}) => {
      'id': 'v$n',
      'fileId': 'f1',
      'versionNumber': n,
      'fileName': 'site-plan.pdf',
      'mimeType': 'application/pdf',
      'sizeBytes': 1024 * n,
      'checksumSha256': 'ab' * 32,
      'uploadedByUserId': 'u$n',
      'uploadedByName': n.isEven ? 'Bea Jones' : 'Alex Smith',
      'changeNote': note,
      'restoredFromVersionNumber': restoredFrom,
      'isCurrent': current,
      'url': '/v1/files/f1/versions/v$n/content',
      'createdAt': '2026-11-0${n}T10:00:00Z',
    };

/// Records calls instead of talking to the API.
class _FakeRepo extends ItemRepository {
  _FakeRepo(this.history) : super(ApiClient.instance);

  FileHistory history;
  final calls = <String>[];

  @override
  Future<FileHistory> fileHistory(String fileId) async => history;

  @override
  Future<FileHistory> uploadFileVersion({
    required String fileId,
    required List<int> bytes,
    required String filename,
    String? changeNote,
  }) async {
    calls.add('upload:$filename:$changeNote');
    history = FileHistory.fromJson({
      'file': _fileJson(version: 3),
      'versions': [_versionJson(3, current: true, note: changeNote), _versionJson(2), _versionJson(1)],
    });
    return history;
  }

  @override
  Future<FileHistory> restoreFileVersion(String fileId, String versionId, {String? changeNote}) async {
    calls.add('restore:$versionId');
    return history;
  }

  @override
  Future<AppFile> checkOutFile(String fileId) async {
    calls.add('checkout');
    return AppFile.fromJson(_fileJson(lock: {
      'userId': 'me',
      'userName': 'Me',
      'lockedAt': '2026-11-15T10:00:00Z',
      'expiresAt': '2026-11-15T14:00:00Z',
    }));
  }

  @override
  Future<AppFile> releaseFile(String fileId) async {
    calls.add('release');
    return AppFile.fromJson(_fileJson());
  }
}

FileHistory _history({Map<String, dynamic>? lock}) => FileHistory.fromJson({
      'file': _fileJson(lock: lock),
      'versions': [_versionJson(2, current: true, note: 'Setbacks revised'), _versionJson(1, restoredFrom: null)],
    });

Widget _host(Widget child, {OrgSettings? settings}) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: settings == null ? child : OrgScope(settings: settings, child: child),
      ),
    );

FileVersionsPanel _panel(_FakeRepo repo, {bool canEdit = true, String? userId = 'me', UploadPicker? pick}) => FileVersionsPanel(
      file: repo.history.file,
      repository: repo,
      canEdit: canEdit,
      currentUserId: userId,
      pickFile: pick,
    );

void main() {
  test('parses versions, locks and history payloads', () {
    final file = AppFile.fromJson(_fileJson(version: 3, lock: {
      'userId': 'u2',
      'userName': 'Bea',
      'lockedAt': '2026-11-15T10:00:00Z',
      'expiresAt': '2026-11-15T14:00:00Z',
    }));
    expect(file.versionNumber, 3);
    expect(file.lock?.userName, 'Bea');
    expect(AppFile.fromJson({'id': 'old', 'createdAt': '2026-01-01T00:00:00Z'}).versionNumber, 1);
    final history = _history();
    expect(history.versions.map((v) => v.versionNumber), [2, 1]);
    expect(history.versions.first.isCurrent, isTrue);
    expect(history.versions.first.sizeLabel, '2 KB');
  });

  testWidgets('shows the badge and the history: who, size, note, current', (tester) async {
    await tester.pumpWidget(_host(_panel(_FakeRepo(_history()))));
    await tester.pumpAndSettle();
    expect(find.text('Version history'), findsOneWidget);
    expect(find.text('v2'), findsWidgets);
    expect(find.text('v1'), findsOneWidget);
    expect(find.text('Current'), findsOneWidget);
    expect(find.text('Setbacks revised'), findsOneWidget);
    expect(find.textContaining('Bea Jones'), findsOneWidget);
    expect(find.textContaining('2 KB'), findsOneWidget);
    expect(find.text('Upload new version'), findsOneWidget);
    expect(find.text('Check out'), findsOneWidget);
  });

  testWidgets('uploads a new version with a change note', (tester) async {
    final repo = _FakeRepo(_history());
    await tester.pumpWidget(_host(_panel(repo, pick: () async => (bytes: [1, 2, 3], name: 'site-plan.pdf'))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upload new version'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Commission comments');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['upload:site-plan.pdf:Commission comments']);
    expect(find.byKey(const ValueKey('file-version-3')), findsOneWidget);
    expect(find.text('Commission comments'), findsOneWidget);
  });

  testWidgets('restores an older version from its menu', (tester) async {
    final repo = _FakeRepo(_history());
    await tester.pumpWidget(_host(_panel(repo)));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('file-version-1')), matching: find.byType(PopupMenuButton<String>)));
    await tester.pumpAndSettle();
    expect(find.text('Delete version'), findsOneWidget);
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['restore:v1']);
  });

  testWidgets('someone else\'s lock disables uploads and offers to break it', (tester) async {
    final repo = _FakeRepo(_history(lock: {
      'userId': 'u2',
      'userName': 'Bea Jones',
      'lockedAt': '2026-11-15T10:00:00Z',
      'expiresAt': '2026-11-15T14:00:00Z',
    }));
    await tester.pumpWidget(_host(_panel(repo)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('file-lock-indicator')), findsOneWidget);
    expect(find.textContaining('Checked out by Bea Jones'), findsOneWidget);
    expect(find.text('Break lock'), findsOneWidget);
    final upload = tester.widget<DfButton>(find.widgetWithText(DfButton, 'Upload new version'));
    expect(upload.onPressed, isNull);
  });

  testWidgets('checks out and releases', (tester) async {
    final repo = _FakeRepo(_history());
    await tester.pumpWidget(_host(_panel(repo)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check out'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You have this file checked out'), findsOneWidget);
    await tester.tap(find.text('Release'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['checkout', 'release']);
    expect(find.text('Check out'), findsOneWidget);
  });

  testWidgets('viewers see history but no editing actions', (tester) async {
    await tester.pumpWidget(_host(_panel(_FakeRepo(_history()), canEdit: false)));
    await tester.pumpAndSettle();
    expect(find.text('Upload new version'), findsNothing);
    expect(find.text('Check out'), findsNothing);
    expect(find.byKey(const ValueKey('file-version-1')), findsOneWidget);
  });

  testWidgets('the check-out hint uses the organisation\'s board noun', (tester) async {
    final settings = OrgSettings.fromJson({
      'account': {'id': 'acc-1', 'name': 'Planning Commission', 'slug': 'pc'},
      'branding': {'displayName': 'Planning Commission', 'primaryColor': null},
      'terminology': {
        'en': {
          'board': {'singular': 'Case file', 'plural': 'Case files'},
        },
      },
      'locale': {'timezone': 'UTC', 'calendar': 'gregorian', 'currency': 'USD'},
      'effective': {'timezone': 'UTC', 'calendar': 'gregorian', 'currency': 'USD', 'language': 'en'},
      'features': <String, bool>{},
      'user': {'language': 'en', 'timezone': null, 'calendarDisplay': null},
      'canEdit': true,
    });
    await tester.pumpWidget(_host(_panel(_FakeRepo(_history())), settings: settings));
    await tester.pumpAndSettle();
    expect(find.textContaining('others on this case file'), findsOneWidget);
  });
}
