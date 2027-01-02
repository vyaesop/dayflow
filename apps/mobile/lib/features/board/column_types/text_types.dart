/// Free-text columns: `text`, `long_text`, `link`, `email`, `phone` and
/// `location`. All filter as text and sort by their lower-cased text.
library;

import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../cell_editors.dart';
import '../view_engine.dart' show FieldKind;
import 'column_type_definition.dart';

class TextColumnType extends ColumnTypeDefinition {
  const TextColumnType() : super('text');

  @override
  IconData get pickerIcon => Icons.notes_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeText;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeText;
  @override
  Widget? chip(CellChipRequest r) => textCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editTextCell(r);
  @override
  FieldKind get fieldKind => FieldKind.text;
}

class LongTextColumnType extends ColumnTypeDefinition {
  const LongTextColumnType() : super('long_text');

  @override
  IconData get pickerIcon => Icons.subject_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeLongText;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeLongText;
  @override
  double get defaultWidth => 220;
  @override
  Widget? chip(CellChipRequest r) => longTextCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editLongTextCell(r);
  @override
  FieldKind get fieldKind => FieldKind.text;
}

class LinkColumnType extends ColumnTypeDefinition {
  const LinkColumnType() : super('link');

  @override
  IconData get pickerIcon => Icons.link_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeLink;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeLink;
  @override
  double get defaultWidth => 190;
  @override
  Widget? chip(CellChipRequest r) => linkCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editLinkCell(r);
  @override
  FieldKind get fieldKind => FieldKind.text;
  @override
  Object? textValue(Map<String, dynamic> cell) => cell['url'] ?? cell['label'];
}

class EmailColumnType extends ColumnTypeDefinition {
  const EmailColumnType() : super('email');

  @override
  IconData get pickerIcon => Icons.alternate_email_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeEmail;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeEmail;
  @override
  double get defaultWidth => 190;
  @override
  Widget? chip(CellChipRequest r) => emailCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editEmailCell(r);
  @override
  FieldKind get fieldKind => FieldKind.text;
  @override
  Object? textValue(Map<String, dynamic> cell) => cell['email'];
}

class PhoneColumnType extends ColumnTypeDefinition {
  const PhoneColumnType() : super('phone');

  @override
  IconData get pickerIcon => Icons.phone_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypePhone;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypePhone;
  @override
  Widget? chip(CellChipRequest r) => phoneCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editPhoneCell(r);
  @override
  FieldKind get fieldKind => FieldKind.text;
  @override
  Object? textValue(Map<String, dynamic> cell) => cell['phone'];
}

class LocationColumnType extends ColumnTypeDefinition {
  const LocationColumnType() : super('location');

  @override
  IconData get pickerIcon => Icons.place_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeLocation;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeLocation;
  @override
  double get defaultWidth => 190;
  @override
  Widget? chip(CellChipRequest r) => locationCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editLocationCell(r);
  @override
  FieldKind get fieldKind => FieldKind.text;
  @override
  Object? textValue(Map<String, dynamic> cell) => cell['address'];
}
