import '../json_reader.dart';
import 'command.dart';
import 'command_id.dart';

/// `{id, type, payload}`. [decode] is the only way the server builds a command;
/// anything it does not expect is `invalidPayload` with the path of the field.
abstract final class CommandCodec {
  static Command decode(Object? json) =>
      readObject(json, const JsonPlace('', strict: true), (fields) {
        final id = fields.required('id', readParsed(CommandId.parse));
        final read = switch (fields.required('type', readString)) {
          'updateSettings' => _updateSettings,
          'createAccount' => _createAccount,
          'deleteAccount' => _deleteAccount,
          'recordTransaction' => _recordTransaction,
          'recordBalance' => _recordBalance,
          'terminateSession' => _terminateSession,
          _ => throw fields.invalid('type'),
        };

        return fields.required(
          'payload',
          (json, at) => readObject(json, at, (payload) => read(id, payload)),
        );
      });

  static Map<String, Object?> encode(Command command) {
    final (type, payload) = switch (command) {
      UpdateSettings() => (
        'updateSettings',
        {
          'language': ?command.language?.name,
          'timeZone': ?command.timeZone,
          'primaryCurrency': ?command.primaryCurrency?.code,
          'secondCurrency': ?command.secondCurrency?.code,
          'thresholds': ?switch (command.thresholds) {
            null => null,
            Thresholds(:final primary, :final second) => {
              'primary': primary.toJson(),
              'second': ?second?.toJson(),
            },
          },
          'modules': ?command.modules?.map((module) => module.name).toList(),
          'setupStep': ?command.setupStep?.name,
        },
      ),
      CreateAccount() => (
        'createAccount',
        {
          'name': command.name,
          'type': command.type.name,
          'currencyRole': command.currencyRole.name,
          'balance': command.balance.toJson(),
        },
      ),
      DeleteAccount() => ('deleteAccount', {'accountId': command.accountId}),
      RecordTransaction() => (
        'recordTransaction',
        {
          'accountId': command.accountId,
          'amount': command.amount.toJson(),
          'occurredAt': command.occurredAt.toUtc().toIso8601String(),
          'intent': command.intent.name,
          'replacesReviewItemId': ?command.replacesReviewItemId,
        },
      ),
      RecordBalance() => (
        'recordBalance',
        {
          'accountId': command.accountId,
          'amount': command.amount.toJson(),
          'kind': command.kind.name,
          'at': command.at.toUtc().toIso8601String(),
        },
      ),
      TerminateSession() => (
        'terminateSession',
        {'sessionId': command.sessionId},
      ),
    };

    return {'id': command.id.value, 'type': type, 'payload': payload};
  }
}

Command _updateSettings(CommandId id, JsonFields payload) => UpdateSettings(
  id,
  language: payload.optional('language', readEnum(Language.values)),
  timeZone: payload.optional('timeZone', readName),
  primaryCurrency: payload.optional('primaryCurrency', readCurrency),
  secondCurrency: payload.optional('secondCurrency', readCurrency),
  thresholds: payload.optional('thresholds', _readThresholds),
  modules: payload.optional('modules', (json, at) {
    final modules = readList(readEnum(Module.values))(json, at);
    final unique = modules.toSet();
    if (unique.length != modules.length) throw payload.invalid('modules');

    return unique;
  }),
  setupStep: payload.optional('setupStep', readEnum(SetupStep.values)),
);

Command _createAccount(CommandId id, JsonFields payload) => CreateAccount(
  id,
  name: payload.required('name', readName),
  type: payload.required('type', readEnum(AccountType.values)),
  currencyRole: payload.required('currencyRole', readEnum(CurrencyRole.values)),
  balance: payload.required('balance', readMoney),
);

Command _deleteAccount(CommandId id, JsonFields payload) =>
    DeleteAccount(id, accountId: payload.required('accountId', readUuid));

Command _recordTransaction(CommandId id, JsonFields payload) =>
    RecordTransaction(
      id,
      accountId: payload.required('accountId', readUuid),
      amount: payload.required('amount', readMoney),
      occurredAt: payload.required('occurredAt', _readMoment),
      intent: payload.required('intent', readEnum(EntryIntent.values)),
      replacesReviewItemId: payload.optional('replacesReviewItemId', readUuid),
    );

Command _recordBalance(CommandId id, JsonFields payload) => RecordBalance(
  id,
  accountId: payload.required('accountId', readUuid),
  amount: payload.required('amount', readMoney),
  kind: payload.required('kind', readEnum(BalanceKind.values)),
  at: payload.required('at', _readMoment),
);

Command _terminateSession(CommandId id, JsonFields payload) =>
    TerminateSession(id, sessionId: payload.required('sessionId', readUuid));

Thresholds _readThresholds(Object? json, JsonPlace at) => readObject(
  json,
  at,
  (fields) => Thresholds(
    primary: fields.required('primary', readAmount),
    second: fields.optional('second', readAmount),
  ),
);

/// With an offset, or it would depend on the time zone of the server, and with a
/// date that `LocalDate` can hold in every time zone.
DateTime _readMoment(Object? json, JsonPlace at) {
  final text = readString(json, at);
  if (!_moment.hasMatch(text)) throw at.invalid();

  // DateTime would make December 1 of November 31.
  readDate(text.substring(0, 10), at);
  final moment = DateTime.parse(text);

  return moment.year > 1 && moment.year < 9999 ? moment : throw at.invalid();
}

final _moment = RegExp(
  r'^\d{4}-\d{2}-\d{2}T([01]\d|2[0-3]):[0-5]\d(:[0-5]\d(\.\d{1,6})?)?'
  r'(Z|[+-]([01]\d|2[0-3]):[0-5]\d)$',
);
