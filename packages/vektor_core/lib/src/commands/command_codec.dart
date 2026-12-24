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
