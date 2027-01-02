import 'dart:convert';

import '../assignment/assignment.dart';
import '../errors/domain_error.dart';
import '../json_reader.dart';
import '../limits.dart';
import '../plan/closing_mark.dart';
import '../plan/deviation_change.dart';
import '../plan/item_ref.dart';
import '../plan/payment_mark.dart';
import '../plan/plan_item_data.dart';
import '../plan/scenario_change.dart';
import '../sharing/share_spec.dart';
import '../sharing/shares.dart';
import '../template/template.dart';
import '../template/template_validator.dart';
import '../time/local_date.dart';
import 'command.dart';
import 'command_id.dart';
import 'import_request.dart';
import 'move_to.dart';
import 'parsed_notification.dart';

/// `{id, type, payload}`. [decode] is the only way the server builds a command;
/// anything it does not expect is `invalidPayload` with the path of the field.
abstract final class CommandCodec {
  static Command decode(Object? json) =>
      readObject(json, const JsonPlace('', strict: true), (fields) {
        final id = fields.required('id', readParsed(CommandId.parse));
        final read = switch (fields.required('type', readString)) {
          'updateSettings' => _updateSettings,
          'createAccount' => _createAccount,
          'archiveAccount' => _archiveAccount,
          'deleteAccount' => _deleteAccount,
          'restoreArchived' => _restoreArchived,
          'recordTransaction' => _recordTransaction,
          'editTransaction' => _editTransaction,
          'deleteTransaction' => _deleteTransaction,
          'recordBalance' => _recordBalance,
          'recordNotification' => _recordNotification,
          'importStatement' => _importStatement,
          'addPlanItem' => _addPlanItem,
          'revisePlanItem' => _revisePlanItem,
          'deletePlanItem' => _deletePlanItem,
          'undoPlanVersion' => _undoPlanVersion,
          'setDeviation' => _setDeviation,
          'archiveGoal' => _archiveGoal,
          'saveTransferRule' => _saveTransferRule,
          'deleteTransferRule' => _deleteTransferRule,
          'markPayment' => _markPayment,
          'confirmPayout' => _confirmPayout,
          'correctPayout' => _correctPayout,
          'replacePayoutTransaction' => _replacePayoutTransaction,
          'answerDelayedPayout' => _answerDelayedPayout,
          'assign' => _assign,
          'unassign' => _unassign,
          'cancelWithdrawal' => _cancelWithdrawal,
          'markEveryday' => _markEveryday,
          'dismissUnrecognized' => _dismissUnrecognized,
          'resolveDuplicate' => _resolveDuplicate,
          'unmerge' => _unmerge,
          'resolveHold' => _resolveHold,
          'saveCounterparty' => _saveCounterparty,
          'archiveCounterparty' => _archiveCounterparty,
          'deleteCounterparty' => _deleteCounterparty,
          'recordDebt' => _recordDebt,
          'editDebtRecord' => _editDebtRecord,
          'deleteDebtRecord' => _deleteDebtRecord,
          'recordExchange' => _recordExchange,
          'invitePartner' => _invitePartner,
          'answerInvitation' => _answerInvitation,
          'breakPair' => _breakPair,
          'setDefaultShares' => _setDefaultShares,
          'recordSharedExpense' => _recordSharedExpense,
          'editSharedExpense' => _editSharedExpense,
          'deleteSharedExpense' => _deleteSharedExpense,
          'recordSettlement' => _recordSettlement,
          'editSettlement' => _editSettlement,
          'deleteSettlement' => _deleteSettlement,
          'saveScenario' => _saveScenario,
          'toggleScenario' => _toggleScenario,
          'deleteScenario' => _deleteScenario,
          'applyScenario' => _applyScenario,
          'saveTemplate' => _saveTemplate,
          'deleteTemplate' => _deleteTemplate,
          'saveNotificationSource' => _saveNotificationSource,
          'deleteNotificationSource' => _deleteNotificationSource,
          'terminateSession' => _terminateSession,
          _ => throw fields.invalid('type'),
        };

        return fields.required(
          'payload',
          (json, at) => readObject(json, at, (payload) => read(id, payload)),
        );
      });

  /// The payload of `importStatement` on its own, for the preview.
  static ImportRequest decodeImport(Object? json) =>
      readObject(json, const JsonPlace('payload', strict: true), _readImport);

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
          'module': ?switch (command.module) {
            null => null,
            (:final module, :final isOn) => {'name': module.name, 'isOn': isOn},
          },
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
      ArchiveAccount() => (
        'archiveAccount',
        {
          'accountId': command.accountId,
          'balanceConfirmed': command.balanceConfirmed,
        },
      ),
      DeleteAccount() => ('deleteAccount', {'accountId': command.accountId}),
      RestoreArchived() => (
        'restoreArchived',
        {
          'kind': command.kind.name,
          'id': command.archivedId,
          'accountId': ?command.accountId,
        },
      ),
      RecordTransaction() => (
        'recordTransaction',
        {
          'accountId': command.accountId,
          'amount': command.amount.toJson(),
          'occurredAt': command.occurredAt.toUtc().toIso8601String(),
          'intent': command.intent.name,
          'replacesReviewItemId': ?command.replacesReviewItemId,
          'assignment': ?command.assignment?.toJson(),
          'otherAccountId': ?command.otherAccountId,
        },
      ),
      EditTransaction() => (
        'editTransaction',
        {
          'transactionId': command.transactionId,
          'otherSideId': ?command.otherSideId,
          'amount': ?command.amount?.toJson(),
          'date': ?command.date?.toString(),
          'time': ?switch (command.time) {
            null => null,
            (:final hour, :final minute) => '${_two(hour)}:${_two(minute)}',
          },
          'accountId': ?command.accountId,
          'otherAmount': ?command.otherAmount?.toJson(),
          'otherAccountId': ?command.otherAccountId,
          'reason': ?command.reason,
        },
      ),
      DeleteTransaction() => (
        'deleteTransaction',
        {
          'transactionId': command.transactionId,
          'otherSideId': ?command.otherSideId,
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
      RecordNotification() => (
        'recordNotification',
        {
          'sourceRef': command.sourceRef,
          'notificationKey': command.notificationKey,
          'package': command.package,
          'postedAt': command.postedAt.toUtc().toIso8601String(),
          'parsed': ?command.parsed?.toJson(),
        },
      ),
      ImportStatement() => ('importStatement', command.request.toJson()),
      AddPlanItem() => (
        'addPlanItem',
        {
          'kind': command.data.type,
          'data': command.data.toJson(),
          'effectiveFrom': '${command.effectiveFrom}',
          'reason': ?command.reason,
          'opening': ?command.opening?.toJson(),
        },
      ),
      RevisePlanItem() => (
        'revisePlanItem',
        {
          'itemId': command.itemId,
          'data': command.data.toJson(),
          'effectiveFrom': '${command.effectiveFrom}',
          'reason': command.reason,
        },
      ),
      DeletePlanItem() => (
        'deletePlanItem',
        {
          'itemId': command.itemId,
          'effectiveFrom': '${command.effectiveFrom}',
          'reason': command.reason,
          'moveTo': ?command.moveTo?.toJson(),
        },
      ),
      ArchiveGoal() => (
        'archiveGoal',
        {'goalId': command.goalId, 'moveTo': ?command.moveTo?.toJson()},
      ),
      SaveTransferRule() => (
        'saveTransferRule',
        {
          'ruleId': ?command.ruleId,
          'toAccountId': command.toAccountId,
          'fromAccountId': ?command.fromAccountId,
          'amount': command.amount.toJson(),
          'target': command.target.toJson(),
        },
      ),
      DeleteTransferRule() => (
        'deleteTransferRule',
        {'ruleId': command.ruleId},
      ),
      UndoPlanVersion() => (
        'undoPlanVersion',
        {'itemId': command.itemId, 'versionId': command.versionId},
      ),
      SetDeviation() => (
        'setDeviation',
        {
          'periodId': command.periodId,
          'item': command.item.toJson(),
          'change': command.change.toJson(),
          'reason': ?command.reason,
        },
      ),
      MarkPayment() => (
        'markPayment',
        {
          'itemId': command.itemId,
          'occurrence': '${command.occurrence}',
          'mark': command.mark.name,
          'transactionId': ?command.transactionId,
        },
      ),
      ConfirmPayout() => (
        'confirmPayout',
        {
          'expectedDate': '${command.expectedDate}',
          'amount': command.amount.toJson(),
          'actualDate': '${command.actualDate}',
          'transactionId': ?command.transactionId,
          if (command.noPayout) 'noPayout': true,
          'closingMarks': [
            for (final mark in command.closingMarks) mark.toJson(),
          ],
          if (command.deviations.isNotEmpty)
            'deviations': [
              for (final (item, change) in command.deviations)
                {'item': item.toJson(), 'change': change.toJson()},
            ],
          'surplusTo': ?command.surplusTo?.toJson(),
        },
      ),
      CorrectPayout() => (
        'correctPayout',
        {
          'payoutId': command.payoutId,
          'amount': command.amount.toJson(),
          'reason': command.reason,
        },
      ),
      ReplacePayoutTransaction() => (
        'replacePayoutTransaction',
        {
          'payoutId': command.payoutId,
          'transactionId': command.transactionId,
          'reason': ?command.reason,
        },
      ),
      AnswerDelayedPayout() => (
        'answerDelayedPayout',
        {'transactionId': command.transactionId, 'isPayout': command.isPayout},
      ),
      Assign() => (
        'assign',
        {
          'transactionId': command.transactionId,
          'assignment': command.assignment.toJson(),
          'expectStatus': ?command.expectStatus?.name,
          'otherAccountId': ?command.otherAccountId,
        },
      ),
      Unassign() => (
        'unassign',
        {
          'transactionId': command.transactionId,
          'assignment': command.assignment.toJson(),
        },
      ),
      CancelWithdrawal() => (
        'cancelWithdrawal',
        {'transactionId': command.transactionId},
      ),
      MarkEveryday() => (
        'markEveryday',
        {'reviewItemId': command.reviewItemId},
      ),
      DismissUnrecognized() => (
        'dismissUnrecognized',
        {'reviewItemId': command.reviewItemId},
      ),
      ResolveDuplicate() => (
        'resolveDuplicate',
        {
          'reviewItemId': command.reviewItemId,
          'decision': command.decision.name,
        },
      ),
      Unmerge() => ('unmerge', {'transactionId': command.transactionId}),
      ResolveHold() => (
        'resolveHold',
        {
          'transactionId': command.transactionId,
          'decision': command.decision.name,
        },
      ),
      SaveCounterparty() => (
        'saveCounterparty',
        {'counterpartyId': ?command.counterpartyId, 'name': command.name},
      ),
      ArchiveCounterparty() => (
        'archiveCounterparty',
        {'counterpartyId': command.counterpartyId},
      ),
      DeleteCounterparty() => (
        'deleteCounterparty',
        {'counterpartyId': command.counterpartyId},
      ),
      RecordDebt() => (
        'recordDebt',
        {
          'counterpartyId': command.counterpartyId,
          'kind': command.kind.name,
          'amount': command.amount.toJson(),
          'date': '${command.date}',
          'expectedDate': ?command.expectedDate?.toString(),
          'transactionId': ?command.transactionId,
          'accountId': ?command.accountId,
          'expectStatus': ?command.expectStatus?.name,
        },
      ),
      EditDebtRecord() => (
        'editDebtRecord',
        {
          'recordId': command.recordId,
          'counterpartyId': command.counterpartyId,
          'kind': command.kind.name,
          'amount': ?command.amount?.toJson(),
          'date': ?command.date?.toString(),
          'expectedDate': ?command.expectedDate?.toString(),
        },
      ),
      DeleteDebtRecord() => (
        'deleteDebtRecord',
        {'recordId': command.recordId},
      ),
      RecordExchange() => (
        'recordExchange',
        {
          'from': _exchangeSide(command.from),
          'to': _exchangeSide(command.to),
          'date': '${command.date}',
          'expectStatus': ?command.expectStatus?.name,
        },
      ),
      InvitePartner() => (
        'invitePartner',
        {'login': command.login, 'currency': ?command.currency?.code},
      ),
      AnswerInvitation() => (
        'answerInvitation',
        {
          'pairId': command.pairId,
          'accept': command.accept,
          'currency': ?command.currency?.code,
        },
      ),
      BreakPair() => ('breakPair', {'pairId': command.pairId}),
      SetDefaultShares() => (
        'setDefaultShares',
        {'pairId': command.pairId, 'shares': command.shares.toJson()},
      ),
      RecordSharedExpense() => (
        'recordSharedExpense',
        {
          'pairId': command.pairId,
          'amount': command.amount.toJson(),
          'date': '${command.date}',
          'payer': command.payer.name,
          'shares': command.shares.toJson(),
          'whatFor': ?command.whatFor,
          'transactionId': ?command.transactionId,
          'accountId': ?command.accountId,
          'expectStatus': ?command.expectStatus?.name,
          'isOtherCurrency': ?command.isOtherCurrency,
        },
      ),
      EditSharedExpense() => (
        'editSharedExpense',
        {
          'expenseId': command.expenseId,
          'amount': ?command.amount?.toJson(),
          'date': ?command.date?.toString(),
          'payer': ?command.payer?.name,
          'shares': ?command.shares?.toJson(),
          'whatFor': ?command.whatFor,
          'isOtherCurrency': ?command.isOtherCurrency,
        },
      ),
      DeleteSharedExpense() => (
        'deleteSharedExpense',
        {'expenseId': command.expenseId},
      ),
      RecordSettlement() => (
        'recordSettlement',
        {
          'pairId': command.pairId,
          'amount': command.amount.toJson(),
          'date': '${command.date}',
          'payer': command.payer.name,
          'transactionId': ?command.transactionId,
          'accountId': ?command.accountId,
          'expectStatus': ?command.expectStatus?.name,
          'isOtherCurrency': ?command.isOtherCurrency,
        },
      ),
      EditSettlement() => (
        'editSettlement',
        {
          'settlementId': command.settlementId,
          'amount': ?command.amount?.toJson(),
          'date': ?command.date?.toString(),
          'payer': ?command.payer?.name,
          'isOtherCurrency': ?command.isOtherCurrency,
        },
      ),
      DeleteSettlement() => (
        'deleteSettlement',
        {'settlementId': command.settlementId},
      ),
      SaveScenario() => (
        'saveScenario',
        {
          'id': ?command.scenarioId,
          'name': command.name,
          'changes': [for (final change in command.changes) change.toJson()],
        },
      ),
      ToggleScenario() => (
        'toggleScenario',
        {'id': command.scenarioId, 'enabled': command.enabled},
      ),
      DeleteScenario() => ('deleteScenario', {'id': command.scenarioId}),
      ApplyScenario() => (
        'applyScenario',
        {'id': command.scenarioId, 'reason': command.reason},
      ),
      SaveTemplate() => (
        'saveTemplate',
        {
          'templateId': ?command.templateId,
          'template': command.template.toJson(),
        },
      ),
      DeleteTemplate() => (
        'deleteTemplate',
        {'templateId': command.templateId},
      ),
      SaveNotificationSource() => (
        'saveNotificationSource',
        {
          'package': command.package,
          'appLabel': command.appLabel,
          'templateId': ?command.templateId,
          'accountId': ?command.accountId,
          'silenceDays': command.silenceDays,
          'warningHidden': command.warningHidden,
        },
      ),
      DeleteNotificationSource() => (
        'deleteNotificationSource',
        {'package': command.package},
      ),
      TerminateSession() => (
        'terminateSession',
        {'sessionId': command.sessionId},
      ),
    };

    return {'id': command.id.value, 'type': type, 'payload': payload};
  }
}

Map<String, Object?> _exchangeSide(ExchangeSide side) => {
  'accountId': side.accountId,
  'amount': ?side.amount?.toJson(),
  'transactionId': ?side.transactionId,
};

Command _updateSettings(CommandId id, JsonFields payload) {
  final modules = payload.optional('modules', (json, at) {
    final modules = readList(readEnum(Module.values))(json, at);
    final unique = modules.toSet();
    if (unique.length != modules.length) throw payload.invalid('modules');

    return unique;
  });
  final module = payload.optional('module', _readModule);
  if (modules != null && module != null) throw payload.invalid('module');

  return UpdateSettings(
    id,
    language: payload.optional('language', readEnum(Language.values)),
    timeZone: payload.optional('timeZone', readName),
    primaryCurrency: payload.optional('primaryCurrency', readCurrency),
    secondCurrency: payload.optional('secondCurrency', readCurrency),
    thresholds: payload.optional('thresholds', _readThresholds),
    modules: modules,
    module: module,
    setupStep: payload.optional('setupStep', readEnum(SetupStep.values)),
  );
}

({Module module, bool isOn}) _readModule(Object? json, JsonPlace at) =>
    readObject(
      json,
      at,
      (fields) => (
        module: fields.required('name', readEnum(Module.values)),
        isOn: fields.required('isOn', readBool),
      ),
    );

Command _createAccount(CommandId id, JsonFields payload) => CreateAccount(
  id,
  name: payload.required('name', readName),
  type: payload.required('type', readEnum(AccountType.values)),
  currencyRole: payload.required('currencyRole', readEnum(CurrencyRole.values)),
  balance: payload.required('balance', readMoney),
);

Command _archiveAccount(CommandId id, JsonFields payload) => ArchiveAccount(
  id,
  accountId: payload.required('accountId', readUuid),
  balanceConfirmed: payload.required('balanceConfirmed', readBool),
);

Command _deleteAccount(CommandId id, JsonFields payload) =>
    DeleteAccount(id, accountId: payload.required('accountId', readUuid));

/// The account is only of a goal.
Command _restoreArchived(CommandId id, JsonFields payload) {
  final kind = payload.required('kind', readEnum(ArchivedKind.values));
  final accountId = payload.optional('accountId', readUuid);
  if (accountId != null && kind != ArchivedKind.goal) {
    throw payload.invalid('accountId');
  }

  return RestoreArchived(
    id,
    kind: kind,
    archivedId: payload.required('id', readUuid),
    accountId: accountId,
  );
}

Command _recordTransaction(CommandId id, JsonFields payload) =>
    RecordTransaction(
      id,
      accountId: payload.required('accountId', readUuid),
      amount: payload.required('amount', readMoney),
      occurredAt: payload.required('occurredAt', _readMoment),
      intent: payload.required('intent', readEnum(EntryIntent.values)),
      replacesReviewItemId: payload.optional('replacesReviewItemId', readUuid),
      assignment: payload.optional('assignment', Assignment.fromJson),
      otherAccountId: payload.optional('otherAccountId', readUuid),
    );

Command _editTransaction(CommandId id, JsonFields payload) => EditTransaction(
  id,
  transactionId: payload.required('transactionId', readUuid),
  otherSideId: payload.optional('otherSideId', readUuid),
  amount: payload.optional('amount', readMoney),
  date: payload.optional('date', _readDay),
  time: payload.optional('time', _readTime),
  accountId: payload.optional('accountId', readUuid),
  otherAmount: payload.optional('otherAmount', readMoney),
  otherAccountId: payload.optional('otherAccountId', readUuid),
  reason: _reason(payload),
);

Command _deleteTransaction(CommandId id, JsonFields payload) =>
    DeleteTransaction(
      id,
      transactionId: payload.required('transactionId', readUuid),
      otherSideId: payload.optional('otherSideId', readUuid),
    );

Command _recordBalance(CommandId id, JsonFields payload) => RecordBalance(
  id,
  accountId: payload.required('accountId', readUuid),
  amount: payload.required('amount', readMoney),
  kind: payload.required('kind', readEnum(BalanceKind.values)),
  at: payload.required('at', _readMoment),
);

Command _recordNotification(CommandId id, JsonFields payload) =>
    RecordNotification(
      id,
      sourceRef: payload.required('sourceRef', readUuid),
      notificationKey: payload.required('notificationKey', _readSha256),
      package: payload.required('package', readName),
      postedAt: payload.required('postedAt', _readMoment),
      parsed: payload.optional('parsed', ParsedNotification.fromJson),
    );

Command _importStatement(CommandId id, JsonFields payload) =>
    ImportStatement(id, _readImport(payload));

ImportRequest _readImport(JsonFields payload) {
  final lines = payload.required(
    'lines',
    readList(_readImportLine, max: maxImportLines),
  );
  final balance = payload.optional('balance', _readStatementBalance);
  if (lines.isEmpty && balance == null ||
      {for (final line in lines) line.lineNo}.length != lines.length) {
    throw payload.invalid('lines');
  }

  return ImportRequest(
    accountId: payload.required('accountId', readUuid),
    fileName: payload.required('fileName', readName),
    fileHash: payload.required('fileHash', _readSha256),
    period: payload.required('period', _readImportPeriod),
    lines: lines,
    balance: balance,
    templateId: payload.required('templateId', readUuid),
    signatureInvalidAccepted: payload.required(
      'signatureInvalidAccepted',
      readBool,
    ),
  );
}

StatementBalance _readStatementBalance(Object? json, JsonPlace at) =>
    readObject(
      json,
      at,
      (balance) => (
        amount: balance.required('amount', readMoney),
        date: balance.required('date', _readDay),
      ),
    );

ImportPeriod _readImportPeriod(Object? json, JsonPlace at) =>
    readObject(json, at, (period) {
      final from = period.required('from', _readDay);
      final to = period.required('to', _readDay);

      return from.compareTo(to) <= 0
          ? (from: from, to: to)
          : throw period.invalid('to');
    });

ImportLine _readImportLine(Object? json, JsonPlace at) => readObject(
  json,
  at,
  (line) => ImportLine(
    lineNo: line.required('lineNo', readInt),
    amount: line.required('amount', readMoney),
    occurredOn: line.required('occurredOn', _readDay),
    occurredAt: line.optional('occurredAt', _readMoment),
    merchant: line.optional('merchant', readName),
    externalId: line.optional('externalId', readName),
    statementLine: line.required('statementLine', readStatementLine),
  ),
);

Command _addPlanItem(CommandId id, JsonFields payload) {
  final kind = payload.required('kind', readString);
  final data = payload.required('data', _readPlanData);
  if (kind != data.type) throw payload.invalid('kind');

  final opening = payload.optional('opening', readPositiveAmount);
  if (opening != null && data is! Goal && data is! Cushion) {
    throw payload.invalid('opening');
  }

  return AddPlanItem(
    id,
    data: data,
    effectiveFrom: payload.required('effectiveFrom', _readPlanDate),
    reason: _reason(payload),
    opening: opening,
  );
}

Command _revisePlanItem(CommandId id, JsonFields payload) => RevisePlanItem(
  id,
  itemId: payload.required('itemId', readUuid),
  data: payload.required('data', _readPlanData),
  effectiveFrom: payload.required('effectiveFrom', _readPlanDate),
  reason: _requiredReason(payload),
);

Command _deletePlanItem(CommandId id, JsonFields payload) => DeletePlanItem(
  id,
  itemId: payload.required('itemId', readUuid),
  effectiveFrom: payload.required('effectiveFrom', _readPlanDate),
  reason: _requiredReason(payload),
  moveTo: payload.optional('moveTo', MoveTo.fromJson),
);

Command _archiveGoal(CommandId id, JsonFields payload) => ArchiveGoal(
  id,
  goalId: payload.required('goalId', readUuid),
  moveTo: payload.optional('moveTo', MoveTo.fromJson),
);

Command _saveTransferRule(CommandId id, JsonFields payload) => SaveTransferRule(
  id,
  ruleId: payload.optional('ruleId', readUuid),
  toAccountId: payload.required('toAccountId', readUuid),
  fromAccountId: payload.optional('fromAccountId', readUuid),
  amount: payload.required('amount', readPositiveAmount),
  target: payload.required('target', SavingsTarget.fromJson),
);

Command _deleteTransferRule(CommandId id, JsonFields payload) =>
    DeleteTransferRule(id, ruleId: payload.required('ruleId', readUuid));

Command _undoPlanVersion(CommandId id, JsonFields payload) => UndoPlanVersion(
  id,
  itemId: payload.required('itemId', readUuid),
  versionId: payload.required('versionId', readUuid),
);

Command _setDeviation(CommandId id, JsonFields payload) => SetDeviation(
  id,
  periodId: payload.required('periodId', readUuid),
  item: payload.required('item', ItemRef.fromJson),
  change: payload.required('change', DeviationChange.fromJson),
  reason: _reason(payload),
);

Command _markPayment(CommandId id, JsonFields payload) {
  final mark = payload.required('mark', readEnum(PaymentMark.values));
  final transactionId = payload.optional('transactionId', readUuid);

  if (transactionId != null && mark != PaymentMark.paid) {
    throw payload.invalid('transactionId');
  }

  return MarkPayment(
    id,
    itemId: payload.required('itemId', readUuid),
    occurrence: payload.required('occurrence', _readPlanDate),
    mark: mark,
    transactionId: transactionId,
  );
}

Command _confirmPayout(CommandId id, JsonFields payload) {
  final noPayout = payload.optional('noPayout', readBool) ?? false;
  final amount = payload.required('amount', readAmount);
  final transactionId = payload.optional('transactionId', readUuid);

  if (noPayout != (amount.minor == 0)) throw payload.invalid('amount');

  if (noPayout && transactionId != null) throw payload.invalid('transactionId');

  return ConfirmPayout(
    id,
    expectedDate: payload.required('expectedDate', _readPlanDate),
    amount: amount,
    actualDate: payload.required('actualDate', _readDay),
    transactionId: transactionId,
    noPayout: noPayout,
    closingMarks: payload.required(
      'closingMarks',
      readList(ClosingMark.fromJson),
    ),
    deviations:
        payload.optional('deviations', readList(_readDeviation)) ?? const [],
    surplusTo: payload.optional('surplusTo', Split.fromJson),
  );
}

Command _correctPayout(CommandId id, JsonFields payload) => CorrectPayout(
  id,
  payoutId: payload.required('payoutId', readUuid),
  amount: payload.required('amount', readAmount),
  reason: _requiredReason(payload),
);

Command _replacePayoutTransaction(CommandId id, JsonFields payload) =>
    ReplacePayoutTransaction(
      id,
      payoutId: payload.required('payoutId', readUuid),
      transactionId: payload.required('transactionId', readUuid),
      reason: _reason(payload),
    );

Command _answerDelayedPayout(CommandId id, JsonFields payload) =>
    AnswerDelayedPayout(
      id,
      transactionId: payload.required('transactionId', readUuid),
      isPayout: payload.required('isPayout', readBool),
    );

(ItemRef, DeviationChange) _readDeviation(Object? json, JsonPlace at) =>
    readObject(
      json,
      at,
      (fields) => (
        fields.required('item', ItemRef.fromJson),
        fields.required('change', DeviationChange.fromJson),
      ),
    );

Command _assign(CommandId id, JsonFields payload) => Assign(
  id,
  transactionId: payload.required('transactionId', readUuid),
  assignment: payload.required('assignment', Assignment.fromJson),
  expectStatus: payload.optional(
    'expectStatus',
    readEnum(ExpectedStatus.values),
  ),
  otherAccountId: payload.optional('otherAccountId', readUuid),
);

Command _unassign(CommandId id, JsonFields payload) => Unassign(
  id,
  transactionId: payload.required('transactionId', readUuid),
  assignment: payload.required('assignment', Assignment.fromJson),
);

Command _cancelWithdrawal(CommandId id, JsonFields payload) => CancelWithdrawal(
  id,
  transactionId: payload.required('transactionId', readUuid),
);

Command _markEveryday(CommandId id, JsonFields payload) =>
    MarkEveryday(id, reviewItemId: payload.required('reviewItemId', readUuid));

Command _dismissUnrecognized(CommandId id, JsonFields payload) =>
    DismissUnrecognized(
      id,
      reviewItemId: payload.required('reviewItemId', readUuid),
    );

Command _resolveDuplicate(CommandId id, JsonFields payload) => ResolveDuplicate(
  id,
  reviewItemId: payload.required('reviewItemId', readUuid),
  decision: payload.required('decision', readEnum(DuplicateDecision.values)),
);

Command _unmerge(CommandId id, JsonFields payload) =>
    Unmerge(id, transactionId: payload.required('transactionId', readUuid));

Command _resolveHold(CommandId id, JsonFields payload) => ResolveHold(
  id,
  transactionId: payload.required('transactionId', readUuid),
  decision: payload.required('decision', readEnum(HoldDecision.values)),
);

Command _saveCounterparty(CommandId id, JsonFields payload) => SaveCounterparty(
  id,
  counterpartyId: payload.optional('counterpartyId', readUuid),
  name: payload.required('name', readName),
);

Command _archiveCounterparty(CommandId id, JsonFields payload) =>
    ArchiveCounterparty(
      id,
      counterpartyId: payload.required('counterpartyId', readUuid),
    );

Command _deleteCounterparty(CommandId id, JsonFields payload) =>
    DeleteCounterparty(
      id,
      counterpartyId: payload.required('counterpartyId', readUuid),
    );

/// The transaction that a record is of: one that is there or a new one.
({String? transactionId, String? accountId, ExpectedStatus? expectStatus})
_readOwnSide(JsonFields payload) {
  final transactionId = payload.optional('transactionId', readUuid);
  final accountId = payload.optional('accountId', readUuid);
  final expectStatus = payload.optional(
    'expectStatus',
    readEnum(ExpectedStatus.values),
  );

  if (transactionId != null && accountId != null) {
    throw payload.invalid('accountId');
  }

  if (transactionId == null && expectStatus != null) {
    throw payload.invalid('expectStatus');
  }

  return (
    transactionId: transactionId,
    accountId: accountId,
    expectStatus: expectStatus,
  );
}

Command _recordDebt(CommandId id, JsonFields payload) {
  final (:transactionId, :accountId, :expectStatus) = _readOwnSide(payload);

  return RecordDebt(
    id,
    counterpartyId: payload.required('counterpartyId', readUuid),
    kind: payload.required('kind', readEnum(DebtKind.values)),
    amount: payload.required('amount', readPositiveAmount),
    date: payload.required('date', _readDay),
    expectedDate: payload.optional('expectedDate', _readPlanDate),
    transactionId: transactionId,
    accountId: accountId,
    expectStatus: expectStatus,
  );
}

Command _editDebtRecord(CommandId id, JsonFields payload) => EditDebtRecord(
  id,
  recordId: payload.required('recordId', readUuid),
  counterpartyId: payload.required('counterpartyId', readUuid),
  kind: payload.required('kind', readEnum(DebtKind.values)),
  amount: payload.optional('amount', readPositiveAmount),
  date: payload.optional('date', _readDay),
  expectedDate: payload.optional('expectedDate', _readPlanDate),
);

Command _deleteDebtRecord(CommandId id, JsonFields payload) =>
    DeleteDebtRecord(id, recordId: payload.required('recordId', readUuid));

Command _recordExchange(CommandId id, JsonFields payload) {
  final from = payload.required('from', _readExchangeSide);
  final to = payload.required('to', _readExchangeSide);
  final expectStatus = payload.optional(
    'expectStatus',
    readEnum(ExpectedStatus.values),
  );

  if (from.transactionId == null &&
      to.transactionId == null &&
      expectStatus != null) {
    throw payload.invalid('expectStatus');
  }

  return RecordExchange(
    id,
    from: from,
    to: to,
    date: payload.required('date', _readDay),
    expectStatus: expectStatus,
  );
}

ExchangeSide _readExchangeSide(Object? json, JsonPlace at) => readObject(
  json,
  at,
  (side) => ExchangeSide(
    accountId: side.required('accountId', readUuid),
    amount: side.optional('amount', readPositiveAmount),
    transactionId: side.optional('transactionId', readUuid),
  ),
);

Command _invitePartner(CommandId id, JsonFields payload) => InvitePartner(
  id,
  login: payload.required('login', readName),
  currency: payload.optional('currency', readCurrency),
);

Command _answerInvitation(CommandId id, JsonFields payload) => AnswerInvitation(
  id,
  pairId: payload.required('pairId', readUuid),
  accept: payload.required('accept', readBool),
  currency: payload.optional('currency', readCurrency),
);

Command _breakPair(CommandId id, JsonFields payload) =>
    BreakPair(id, pairId: payload.required('pairId', readUuid));

Command _setDefaultShares(CommandId id, JsonFields payload) => SetDefaultShares(
  id,
  pairId: payload.required('pairId', readUuid),
  shares: payload.required('shares', (json, at) {
    final shares = ShareSpec.fromJson(json, at);

    // Those are of one amount.
    return shares is AmountShares ? throw at.field('type').invalid() : shares;
  }),
);

Command _recordSharedExpense(CommandId id, JsonFields payload) {
  final payer = payload.required('payer', readEnum(Payer.values));
  final (:transactionId, :accountId, :expectStatus) = _readOwnSide(payload);

  if (payer == Payer.partner) {
    if (transactionId != null) throw payload.invalid('transactionId');

    if (accountId != null) throw payload.invalid('accountId');
  }

  final isOtherCurrency = payload.optional('isOtherCurrency', readBool);

  if ((isOtherCurrency ?? false) &&
      (payer == Payer.partner || transactionId != null || accountId != null)) {
    throw payload.invalid('isOtherCurrency');
  }

  return RecordSharedExpense(
    id,
    pairId: payload.required('pairId', readUuid),
    amount: payload.required('amount', readPositiveAmount),
    date: payload.required('date', _readDay),
    payer: payer,
    shares: payload.required('shares', ShareSpec.fromJson),
    whatFor: payload.optional('whatFor', _readWhatFor),
    transactionId: transactionId,
    accountId: accountId,
    expectStatus: expectStatus,
    isOtherCurrency: isOtherCurrency,
  );
}

Command _editSharedExpense(CommandId id, JsonFields payload) =>
    EditSharedExpense(
      id,
      expenseId: payload.required('expenseId', readUuid),
      amount: payload.optional('amount', readPositiveAmount),
      date: payload.optional('date', _readDay),
      payer: payload.optional('payer', readEnum(Payer.values)),
      shares: payload.optional('shares', ShareSpec.fromJson),
      whatFor: payload.optional('whatFor', _readWhatFor),
      isOtherCurrency: payload.optional('isOtherCurrency', readBool),
    );

Command _deleteSharedExpense(CommandId id, JsonFields payload) =>
    DeleteSharedExpense(id, expenseId: payload.required('expenseId', readUuid));

/// It can be empty.
String _readWhatFor(Object? json, JsonPlace at) =>
    readString(json, at).trim().isEmpty ? '' : readName(json, at);

Command _recordSettlement(CommandId id, JsonFields payload) {
  final (:transactionId, :accountId, :expectStatus) = _readOwnSide(payload);
  final isOtherCurrency = payload.optional('isOtherCurrency', readBool);

  if ((isOtherCurrency ?? false) &&
      (transactionId != null || accountId != null)) {
    throw payload.invalid('isOtherCurrency');
  }

  return RecordSettlement(
    id,
    pairId: payload.required('pairId', readUuid),
    amount: payload.required('amount', readPositiveAmount),
    date: payload.required('date', _readDay),
    payer: payload.required('payer', readEnum(Payer.values)),
    transactionId: transactionId,
    accountId: accountId,
    expectStatus: expectStatus,
    isOtherCurrency: isOtherCurrency,
  );
}

Command _editSettlement(CommandId id, JsonFields payload) => EditSettlement(
  id,
  settlementId: payload.required('settlementId', readUuid),
  amount: payload.optional('amount', readPositiveAmount),
  date: payload.optional('date', _readDay),
  payer: payload.optional('payer', readEnum(Payer.values)),
  isOtherCurrency: payload.optional('isOtherCurrency', readBool),
);

Command _deleteSettlement(CommandId id, JsonFields payload) => DeleteSettlement(
  id,
  settlementId: payload.required('settlementId', readUuid),
);

Command _saveScenario(CommandId id, JsonFields payload) => SaveScenario(
  id,
  scenarioId: payload.optional('id', readUuid),
  name: payload.required('name', readName),
  changes: payload.required(
    'changes',
    readList(_readScenarioChange, max: maxScenarioChanges),
  ),
);

ScenarioChange _readScenarioChange(Object? json, JsonPlace at) {
  final change = ScenarioChange.fromJson(json, at);
  if (change.from.year > maxPlanYear) throw at.field('from').invalid();

  if (change case IncomeChange(:final usual, :final cautious)) {
    _checkPlanData(ExpectedIncome(usual: usual, cautious: cautious), at);
  }

  return change;
}

Command _toggleScenario(CommandId id, JsonFields payload) => ToggleScenario(
  id,
  scenarioId: payload.required('id', readUuid),
  enabled: payload.required('enabled', readBool),
);

Command _deleteScenario(CommandId id, JsonFields payload) =>
    DeleteScenario(id, scenarioId: payload.required('id', readUuid));

Command _applyScenario(CommandId id, JsonFields payload) => ApplyScenario(
  id,
  scenarioId: payload.required('id', readUuid),
  reason: _requiredReason(payload),
);

Command _saveTemplate(CommandId id, JsonFields payload) => SaveTemplate(
  id,
  templateId: payload.optional('templateId', readUuid),
  template: payload.required('template', _readTemplate),
);

Command _deleteTemplate(CommandId id, JsonFields payload) =>
    DeleteTemplate(id, templateId: payload.required('templateId', readUuid));

Command _saveNotificationSource(CommandId id, JsonFields payload) =>
    SaveNotificationSource(
      id,
      package: payload.required('package', readName),
      appLabel: payload.required('appLabel', readName),
      templateId: payload.optional('templateId', readUuid),
      accountId: payload.optional('accountId', readUuid),
      silenceDays: payload.required('silenceDays', _readSilenceDays),
      warningHidden: payload.required('warningHidden', readBool),
    );

Command _deleteNotificationSource(CommandId id, JsonFields payload) =>
    DeleteNotificationSource(
      id,
      package: payload.required('package', readName),
    );

Command _terminateSession(CommandId id, JsonFields payload) =>
    TerminateSession(id, sessionId: payload.required('sessionId', readUuid));

String _readSha256(Object? json, JsonPlace at) {
  final text = readString(json, at);

  return _sha256.hasMatch(text) ? text : throw at.invalid();
}

final _sha256 = RegExp(r'^[0-9a-f]{64}$');

int _readSilenceDays(Object? json, JsonPlace at) {
  final days = readInt(json, at);

  return days >= 1 && days <= maxSilenceDays ? days : throw at.invalid();
}

Thresholds _readThresholds(Object? json, JsonPlace at) => readObject(
  json,
  at,
  (fields) => Thresholds(
    primary: fields.required('primary', readAmount),
    second: fields.optional('second', readAmount),
  ),
);

/// A date that `LocalDate` can hold in every time zone.
LocalDate _readDay(Object? json, JsonPlace at) {
  final date = readDate(json, at);

  return date.year > 1 && date.year < 9999 ? date : throw at.invalid();
}

ClockTime _readTime(Object? json, JsonPlace at) {
  final match = _time.firstMatch(readString(json, at));
  if (match == null) throw at.invalid();

  return (hour: int.parse(match[1]!), minute: int.parse(match[2]!));
}

final _time = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');

String _two(int number) => '$number'.padLeft(2, '0');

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

PlanItemData _readPlanData(Object? json, JsonPlace at) {
  final data = PlanItemData.fromJson(json, at);
  _checkPlanData(data, at);

  return data;
}

void _checkPlanData(PlanItemData data, JsonPlace at) {
  if (data.validate().firstOrNull case final error?) {
    throw error.code == DomainErrorCode.invalidPayload
        ? at.field(error.field).invalid()
        : DomainError(error.code);
  }
}

Template _readTemplate(Object? json, JsonPlace at) {
  final template = Template.fromJson(json, at);
  if (utf8.encode(jsonEncode(json)).length > maxTemplateBytes) {
    throw at.invalid();
  }

  final errors = TemplateValidator.validate(template);
  if (errors.isNotEmpty) {
    throw DomainError(DomainErrorCode.templateInvalid, {
      'fields': [for (final error in errors) error.field],
    });
  }

  return template;
}

LocalDate _readPlanDate(Object? json, JsonPlace at) {
  final date = readDate(json, at);

  return date.year > maxPlanYear ? throw at.invalid() : date;
}

/// Null when there is none: a blank one says nothing.
String? _reason(JsonFields payload) {
  final reason = payload.optional('reason', readReason);

  return reason == null || reason.trim().isEmpty ? null : reason;
}

String _requiredReason(JsonFields payload) =>
    _reason(payload) ??
    (throw const DomainError(DomainErrorCode.reasonRequired));
