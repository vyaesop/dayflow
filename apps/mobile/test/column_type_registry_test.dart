import 'dart:ui' show Locale;

import 'package:dayflow/features/board/column_types/column_type_registry.dart';
import 'package:dayflow/features/board/columns_sheet.dart';
import 'package:dayflow/features/board/view_engine.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

const _knownTypes = [
  'status', 'people', 'date', 'text', 'number', 'tags', 'dropdown', 'checkbox', 'timeline', 'vote', //
  'location', 'link', 'long_text', 'email', 'phone', 'files', 'rating', 'item_id', 'creation_log',
  'last_updated', 'auto_number', 'sprint', 'item_type', 'dependency', 'connect_boards', 'mirror',
  'formula', 'time_tracking', 'progress', 'approval', 'currency', 'geo',
];

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  test('every known column type has a definition with a matching id', () {
    for (final type in _knownTypes) {
      expect(ColumnTypes.isRegistered(type), isTrue, reason: type);
      expect(ColumnTypes.of(type).id, type);
    }
    expect(ColumnTypes.all.map((d) => d.id).toSet(), hasLength(ColumnTypes.all.length), reason: 'duplicate ids');
  });

  test('filter kind, operators and wrappers agree with the definition', () {
    for (final def in ColumnTypes.all) {
      expect(fieldKindForType(def.id), def.fieldKind, reason: def.id);
      final kind = def.fieldKind;
      if (kind != null) expect(operatorsFor(kind), isNotEmpty, reason: def.id);
      expect(columnTypeIcon(def.id), def.icon, reason: def.id);
      expect(columnTypeLabel(def.id, l10n: en), def.label(en), reason: def.id);
      expect(def.defaultWidth, greaterThan(0), reason: def.id);
    }
  });

  test('unknown types fall back to the default behaviour', () {
    final def = ColumnTypes.of('mystery_type');
    expect(ColumnTypes.isRegistered('mystery_type'), isFalse);
    expect(def.fieldKind, isNull);
    expect(def.defaultWidth, 160);
    expect(def.label(en), 'mystery type');
    expect(def.sentenceLabel(en), 'mystery_type');
    expect(def.hasFooterSummaryToggle, isFalse);
  });

  test('picker lists the mobile-creatable types in catalog order', () {
    expect(columnTypeCatalog.map((e) => e.type), ColumnTypes.pickable.map((d) => d.id));
    expect(columnTypeCatalog.first.type, 'status');
    expect(columnTypeCatalog.where((e) => e.boardInfo).map((e) => e.type),
        ['item_id', 'creation_log', 'last_updated', 'auto_number']);
    expect(columnTypeCatalog.map((e) => e.type),
        containsAll(['formula', 'progress', 'time_tracking', 'connect_boards', 'mirror', 'dependency']));
    expect(columnTypeCatalog.map((e) => e.type), isNot(contains('sprint')));
  });
}
