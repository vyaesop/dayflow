/// Client-side registry of board column types.
///
/// To add a column type: write a [ColumnTypeDefinition] subclass (see the
/// files next to this one), add its l10n strings, and list it in
/// [ColumnTypes.all]. Nothing else switches on `column.type`.
library;

import 'board_info_types.dart';
import 'choice_types.dart';
import 'column_type_definition.dart';
import 'agile_types.dart';
import 'approval_type.dart';
import 'date_types.dart';
import 'geo_type.dart';
import 'money_types.dart';
import 'number_types.dart';
import 'people_types.dart';
import 'simple_types.dart';
import 'text_types.dart';

export 'column_type_definition.dart' show ColumnTypeDefinition, FallbackColumnType;

abstract final class ColumnTypes {
  /// Every registered type. Types with a picker icon appear in the
  /// "Add column" picker in this order.
  static const List<ColumnTypeDefinition> all = [
    StatusColumnType(),
    PeopleColumnType(),
    DateColumnType(),
    TimelineColumnType(),
    TextColumnType(),
    LongTextColumnType(),
    NumberColumnType(),
    CurrencyColumnType(),
    ApprovalColumnType(),
    CheckboxColumnType(),
    DropdownColumnType(),
    TagsColumnType(),
    LinkColumnType(),
    EmailColumnType(),
    PhoneColumnType(),
    LocationColumnType(),
    GeoColumnType(),
    FilesColumnType(),
    RatingColumnType(),
    VoteColumnType(),
    ItemIdColumnType(),
    CreationLogColumnType(),
    LastUpdatedColumnType(),
    // Created by the board's agile settings, not from the picker.
    SprintColumnType(),
    ItemTypeColumnType(),
    AutoNumberColumnType(),
    // Known to the API but not yet rendered or editable on mobile: they keep
    // the fallback behaviour and stay out of the picker.
    FallbackColumnType('dependency'),
    FallbackColumnType('connect_boards'),
    FallbackColumnType('mirror'),
    FallbackColumnType('formula'),
    FallbackColumnType('time_tracking'),
    FallbackColumnType('progress'),
  ];

  static final Map<String, ColumnTypeDefinition> _byId = {for (final d in all) d.id: d};

  /// The definition of [type]; a [FallbackColumnType] when none is registered.
  static ColumnTypeDefinition of(String type) => _byId[type] ?? FallbackColumnType(type);

  /// True when [type] has a registered definition.
  static bool isRegistered(String type) => _byId.containsKey(type);

  /// Types offered by the "Add column" picker, in picker order.
  static Iterable<ColumnTypeDefinition> get pickable => all.where((d) => d.pickerIcon != null);
}
