import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../import/pdf_reader.dart';
import '../../import/signed_file.dart';
import '../../import/statement_import.dart';
import '../../parse/statement_parser.dart';

/// Of the files with a statement.
const statementExtensions = ['csv', 'pdf', 'p7s'];

/// How much of a list is shown at first, and with each press on "more".
const firstLines = 8;
const moreLines = 100;

/// Whether the import would record a line that nobody knows yet.
bool hasNew(StatementPreview preview) =>
    preview.result!.lines.any((line) => line.status != ImportLineStatus.known);

/// Why the file cannot be imported, from a `StatementRefused`.
String refusedFileText(AppLocalizations texts, DomainError error) =>
    error.code == DomainErrorCode.fileTooLarge
    ? texts.statementTooLarge
    : unreadableText(texts, unreadableReason(error));

String unreadableText(AppLocalizations texts, UnreadableReason? reason) =>
    texts.statementUnreadable(switch (reason) {
      UnreadableReason.tooLarge => texts.statementReasonTooLarge,
      UnreadableReason.timeout => texts.statementReasonTimeout,
      UnreadableReason.damaged => texts.statementReasonDamaged,
      UnreadableReason.unsupported => texts.statementReasonProtection,
      UnreadableReason.noContent => texts.statementReasonNoContent,
      UnreadableReason.wrongTemplate => texts.statementReasonTemplate,
      UnreadableReason.failed || null => texts.statementReasonFailed,
    });

/// Null when the file is only too large.
UnreadableReason? unreadableReason(DomainError error) =>
    UnreadableReason.values.asNameMap()[error.params['reason']];

String unparsedText(AppLocalizations texts, UnparsedReason reason) =>
    switch (reason) {
      UnparsedReason.noAmount => texts.statementLineNoAmount,
      UnparsedReason.zeroAmount => texts.statementLineZero,
      UnparsedReason.otherCurrency => texts.statementLineCurrency,
      UnparsedReason.noDate => texts.statementLineNoDate,
      UnparsedReason.movedCells => texts.statementLineCells,
      UnparsedReason.otherBalance => texts.statementLineBalance,
      UnparsedReason.futureDate => texts.statementLineFuture,
    };

/// What is wrong with the signature. Null when nothing is.
({String title, String text})? signatureText(
  AppLocalizations texts,
  SignatureCheck signature,
) => switch (signature.state) {
  SignatureState.none || SignatureState.valid => null,
  SignatureState.invalid => (
    title: texts.statementSignature,
    text: texts.statementSignatureText,
  ),
  SignatureState.unverified => (
    title: texts.statementUnverified,
    text: switch (signature.reason!) {
      UnverifiedReason.unknownAlgorithm => texts.statementSignatureUnknown,
      UnverifiedReason.weakAlgorithm => texts.statementSignatureWeak,
      UnverifiedReason.noCertificate => texts.statementSignatureNobody,
      UnverifiedReason.notSigned => texts.statementSignatureNone,
    },
  ),
};

/// [bytes] in whole KB or MB, never 0.
String fileSizeText(AppLocalizations texts, int bytes) => bytes < 1000000
    ? texts.statementSizeKb((bytes / 1000).ceil())
    : texts.statementSizeMb((bytes / 1000000).round());

/// A template of statements in a list.
String statementTemplateName(StatementTemplate template) =>
    template.name ?? template.fileName ?? template.header!;

/// The column of a table that says whether an operation is finished, as the bank
/// calls it. The template does not read it.
String? statusColumn(StatementTemplate template) {
  final separator = template.separator?.character;
  if (separator == null) return null;

  return template.header
      ?.split(separator)
      .map((name) => name.replaceAll('"', '').trim())
      .where(_status.hasMatch)
      .firstOrNull;
}

final _status = ruleRegExp(
  r'\b(?:status|state|estado|stan|статус|состояние|стан)\b',
);
