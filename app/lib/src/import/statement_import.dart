import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../local/auth.dart';
import '../local/time_zone.dart';
import '../parse/parse_runner.dart';
import '../parse/statement_parser.dart';
import '../parse/statement_text.dart';
import '../parse/template_matcher.dart';
import 'container_unpacker.dart';
import 'file_access.dart';
import 'pdf_reader.dart';
import 'signed_file.dart';
import 'unpack_task.dart';

/// The server takes no longer request.
const maxImportRequestBytes = 16 * 1024 * 1024;

/// How far the import of a statement is.
sealed class ImportState {
  const ImportState();
}

class NoStatement extends ImportState {
  const NoStatement();
}

/// The user has chosen a file for an account.
sealed class ChosenStatement extends ImportState {
  const ChosenStatement(this.file);

  final StatementFile file;
}

/// [size] is in bytes, null until the file is read, and for one that is too
/// large.
typedef StatementFile = ({String name, int? size, String accountId});

class ReadingStatement extends ChosenStatement {
  const ReadingStatement(super.file);
}

/// Goes on with [StatementImport.retry].
class PasswordNeeded extends ChosenStatement {
  const PasswordNeeded(super.file, {required this.isWrong});

  /// There was one.
  final bool isWrong;
}

/// None fits the file, or several do. Goes on with [StatementImport.retry].
class TemplateNeeded extends ChosenStatement {
  const TemplateNeeded(super.file, {required this.isProtected});

  /// The password is needed again: it is not kept.
  final bool isProtected;
}

/// [error] is `fileTooLarge`, or `couldNotReadFile` with the name of an
/// [UnreadableReason] as `reason`.
class StatementRefused extends ChosenStatement {
  const StatementRefused(super.file, this.error, {this.templateId});

  final DomainError error;

  /// The one that the file was read with.
  final String? templateId;
}

/// What a template for the file is made with. [today] is the day of the user.
typedef StatementSample = ({
  String fileName,
  Unpacked unpacked,
  Currency currency,
  LocalDate today,
});

/// What the template has read, and what the server would do with it.
class StatementPreview extends ChosenStatement {
  const StatementPreview._(
    super.file,
    this._attempt, {
    required this.templateId,
    required this.statement,
    required this.signature,
    required this._fileHash,
    required this._commandId,
    this.isSignatureAccepted = false,
    this.result,
  });

  /// The reading that it is of.
  final _Attempt _attempt;
  final String templateId;

  /// Its `unparsed` lines stay on the device.
  final ParsedStatement statement;
  final SignatureCheck signature;

  /// By "import anyway".
  final bool isSignatureAccepted;

  /// Null: nothing of the statement was sent, or no answer has come.
  final ImportPreview? result;
  final String _fileHash;

  /// One for the import, however often it is sent.
  final CommandId _commandId;

  /// Until [StatementImport.check] with `importAnyway` nothing is sent.
  bool get needsConsent => !_isSigned && !isSignatureAccepted;

  bool get _isSigned => switch (signature.state) {
    SignatureState.none || SignatureState.valid => true,
    SignatureState.unverified || SignatureState.invalid => false,
  };

  /// There is nothing to import, only lines that were not read.
  bool get isEmpty => statement.lines.isEmpty && statement.balance == null;

  /// Whether [StatementImport.confirm] can be called.
  bool get canImport => result != null && result!.alreadyImportedAt == null;

  StatementPreview _with({
    required bool isSignatureAccepted,
    ImportPreview? result,
  }) => StatementPreview._(
    file,
    _attempt,
    templateId: templateId,
    statement: statement,
    signature: signature,
    fileHash: _fileHash,
    commandId: _commandId,
    isSignatureAccepted: isSignatureAccepted,
    result: result,
  );

  ImportStatement get _command => ImportStatement(_commandId, _request);

  /// Of the import. The request of the preview is a part of it.
  int get _sentBytes =>
      utf8.encode(jsonEncode(CommandCodec.encode(_command))).length;

  /// All that leaves the device. Not for one that [isEmpty].
  ImportRequest get _request {
    final ParsedStatement(:lines, :period, :balance) = statement;

    return ImportRequest(
      accountId: file.accountId,
      fileName: cutText(file.name, maxNameLength),
      fileHash: _fileHash,
      // One with only a balance has no other day.
      period: period ?? (from: balance!.date, to: balance.date),
      lines: lines,
      balance: balance,
      templateId: templateId,
      signatureInvalidAccepted: !_isSigned && isSignatureAccepted,
    );
  }
}

class StatementImported extends ChosenStatement {
  const StatementImported(super.file, this.preview);

  final StatementPreview preview;
}

/// The import of one statement at a time (UC-16). What the file is like is in
/// the [state]; the methods throw only what the server or the connection
/// refuses. The file and the password stay here: the file until [clear] or the
/// end of the import, the password for one call.
class StatementImport {
  StatementImport(
    this._session,
    this._runner, {
    this._readTimeout = const Duration(seconds: 30),
  });

  final Session _session;
  final ParseRunner _runner;

  /// For one reading of a file, with all its steps.
  final Duration _readTimeout;

  final _state = ValueNotifier<ImportState>(const NoStatement());

  /// The last reading. An earlier one changes nothing any more.
  _Attempt? _attempt;

  /// How many readings were asked for or forgotten: some have not begun yet.
  var _calls = 0;

  ValueListenable<ImportState> get state => _state;

  /// The contents of the file, for a template. Null until they are open, and
  /// after [clear]. [retry] opens the file again.
  StatementSample? get sample => _attempt?.sample;

  /// Reads the [file] and asks the server what an import into the account would
  /// do. Throws `notFound` when the account is not active any more.
  Future<void> preview(
    PickedFile file, {
    required String accountId,
    String? password,
  }) async {
    final call = ++_calls;
    final Currency currency;
    try {
      currency = await _currencyOf(accountId);
    } on DomainError {
      await file.discard();
      rethrow;
    }
    if (call != _calls) return file.discard();

    // The system lets a name have line breaks and marks of the direction.
    final attempt = _begin(_Attempt(oneLine(file.name), accountId));
    _show(attempt, ReadingStatement(attempt.file));

    try {
      attempt.bytes = await file.read(maxBytes: maxStatementBytes);
    } on FileTooLarge {
      return _refuse(attempt, const DomainError(DomainErrorCode.fileTooLarge));
    } on Exception {
      return _refuse(attempt, _couldNotRead(UnreadableReason.failed));
    }

    await _read(attempt, currency, password);
  }

  /// The same file once more: with a [password], with the template that the user
  /// has chosen, or after the template was corrected. A template stays chosen.
  Future<void> retry({String? password, String? templateId}) async {
    final last = _attempt;
    final bytes = last?.bytes;
    if (last == null || bytes == null) return;

    final call = ++_calls;
    final currency = await _currencyOf(last.accountId);
    if (call != _calls) return;

    final attempt = _begin(
      _Attempt(
        last.name,
        last.accountId,
        templateId: templateId ?? last.templateId,
      )..bytes = bytes,
    );
    await _read(attempt, currency, password);
  }

  /// Asks the server about [preview], which was read already: after "import
  /// anyway", or when no answer has come. Sends nothing when the [preview] is not
  /// the last one any more, or [StatementPreview.isEmpty].
  Future<void> check(
    StatementPreview preview, {
    bool importAnyway = false,
  }) async {
    final attempt = preview._attempt;
    if (attempt != _attempt || preview.isEmpty) return;

    final accepted = preview._with(
      isSignatureAccepted: preview.isSignatureAccepted || importAnyway,
    );
    if (accepted.needsConsent) {
      throw const DomainError(DomainErrorCode.signatureInvalid);
    }

    try {
      if (!(await _session.engine.status.first).online) {
        throw const ConnectionNeeded();
      }

      _show(
        attempt,
        accepted._with(
          isSignatureAccepted: accepted.isSignatureAccepted,
          result: await _session.api.previewImport(accepted._request),
        ),
      );
    } on DomainError {
      _show(attempt, accepted);
      if (attempt == _attempt) rethrow;
    }
  }

  /// Imports the lines that were read, "the rest" when some were not. After an
  /// error it can be called again with the same [preview]: nothing is imported
  /// twice. Only when the preview `canImport`. Sends nothing when it is not the
  /// last one any more.
  Future<void> confirm(StatementPreview preview) async {
    if (!preview.canImport) throw StateError('Not checked');

    final attempt = preview._attempt;
    if (attempt != _attempt) return;

    await _session.data.submit(preview._command);
    if (attempt != _attempt) return;

    _begin(null);
    _state.value = StatementImported(preview.file, preview);
  }

  /// Forgets the file.
  void clear() {
    _calls++;
    _begin(null);
    _state.value = const NoStatement();
  }

  /// Takes the place of the last reading, and forgets its file.
  T _begin<T extends _Attempt?>(T attempt) {
    _attempt
      ?..bytes = null
      ..sample = null;
    _attempt = attempt;

    return attempt;
  }

  Future<void> _read(
    _Attempt attempt,
    Currency currency,
    String? password,
  ) async {
    final data = _session.data;
    final bytes = attempt.bytes!;
    final hasPassword = password != null && password.isNotEmpty;
    final runner = _SharedTimeRunner(_runner, _readTimeout);
    // Then "too large" is about the lines.
    var isUnpacked = false;
    String? templateId;
    _show(attempt, ReadingStatement(attempt.file));

    try {
      final unpacked = await ContainerUnpacker(runner)
          .unpack(bytes, password: password);
      isUnpacked = true;
      // After the end of the session the database is closed.
      if (attempt != _attempt) return;

      final today = dayOf(inTimeZone(data.now(), await data.timeZone()));
      if (attempt != _attempt) return;

      attempt.sample = (
        fileName: attempt.name,
        unpacked: unpacked,
        currency: currency,
        today: today,
      );
      final templates = await data.statementTemplates.first;
      final template = attempt.templateId == null
          ? await TemplateMatcher(runner).pick(
              [for (final saved in templates) saved.template],
              unpacked,
              fileName: attempt.name,
            )
          : null;
      final saved = templates
          .where(
            (saved) =>
                saved.id == attempt.templateId || saved.template == template,
          )
          .firstOrNull;
      if (saved == null) {
        return _show(
          attempt,
          TemplateNeeded(attempt.file, isProtected: hasPassword),
        );
      }

      templateId = saved.id;
      final statement = await StatementParser(runner)
          .parse(saved.template, unpacked, currency: currency, today: today);
      final preview = StatementPreview._(
        attempt.file,
        attempt,
        templateId: saved.id,
        statement: statement,
        signature: unpacked.signature,
        fileHash: '${sha256.convert(bytes)}',
        commandId: data.newCommandId(),
      );
      if (!preview.isEmpty && preview._sentBytes > maxImportRequestBytes) {
        return _refuse(
          attempt,
          const DomainError(DomainErrorCode.fileTooLarge),
        );
      }
      if (preview.isEmpty || preview.needsConsent) {
        return _show(attempt, preview);
      }

      // Of a file that is forgotten nothing is sent.
      if (attempt == _attempt) await check(preview);
    } on WrongPassword {
      _show(attempt, PasswordNeeded(attempt.file, isWrong: hasPassword));
    } on Unreadable catch (error) {
      _refuse(
        attempt,
        isUnpacked && error.reason == UnreadableReason.tooLarge
            ? const DomainError(DomainErrorCode.fileTooLarge)
            : _couldNotRead(error.reason),
        templateId: templateId,
      );
    }
  }

  void _refuse(_Attempt attempt, DomainError error, {String? templateId}) =>
      _show(
        attempt,
        StatementRefused(attempt.file, error, templateId: templateId),
      );

  /// Not when another call has begun since, or after [clear].
  void _show(_Attempt? attempt, ImportState state) {
    if (attempt == _attempt) _state.value = state;
  }

  static DomainError _couldNotRead(UnreadableReason reason) =>
      DomainError(DomainErrorCode.couldNotReadFile, {'reason': reason.name});

  Future<Currency> _currencyOf(String accountId) async {
    final data = _session.data;
    final account = (await data.accounts.first)
        .where((account) => account.id == accountId)
        .firstOrNull;
    final settings = await data.settings.first;

    return switch (account?.isPrimary) {
          null => null,
          true => settings?.primaryCurrency,
          false => settings?.secondCurrency,
        } ??
        (throw const DomainError(DomainErrorCode.notFound));
  }
}

/// Gives several tasks the time of one.
class _SharedTimeRunner implements ParseRunner {
  _SharedTimeRunner(this._runner, this._left);

  final ParseRunner _runner;
  Duration _left;

  @override
  Future<T> run<T>(
    ParseTask<T> task,
    Duration timeout, {
    void Function()? onStart,
  }) async {
    if (_left <= Duration.zero) throw const ParseTimeout();

    final watch = Stopwatch();
    try {
      return await _runner.run(task, _left, onStart: watch.start);
    } finally {
      _left -= watch.elapsed;
    }
  }
}

/// One call that reads the file.
class _Attempt {
  _Attempt(this.name, this.accountId, {this.templateId});

  final String name;
  final String accountId;

  /// Null: it is found by the file.
  final String? templateId;

  /// A picked file is read once: Android deletes its copy then.
  Uint8List? bytes;
  StatementSample? sample;

  StatementFile get file =>
      (name: name, size: bytes?.length, accountId: accountId);
}
