import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/debt.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../accounts/restore_button.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../assign/assign_parts.dart';
import '../assign/assign_subject.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../control.dart';
import '../done_message.dart';
import '../feed/can_spend.dart';
import '../feed/feed_notes.dart';
import '../history/transaction_screen.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../plan/date_field.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'debt_text.dart';
import 'debts_builder.dart';
import 'debts_off_block.dart';
import 'delete_debt_screen.dart';
import 'who_field.dart';

/// What was typed already when a debt begins as an entry of a transaction.
typedef DebtEntry = ({
  Money amount,
  LocalDate day,
  Account account,

  /// An expense.
  bool isGiven,
});

/// A loan or a repayment with a person outside the app: a new one, the content
/// of a [record], or what a transaction was for. Closes with true when it is
/// saved (UC-20).
class DebtFormScreen extends StatefulWidget {
  const DebtFormScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    this.person,
    this.repayment,
    this.record,
    this.subject,
    this.entry,
    this.onMayBeSaved,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Null: it is asked.
  final Counterparty? person;

  /// The kind of a repayment, which is not asked then.
  final DebtKind? repayment;
  final DebtRecord? record;

  /// The transaction that is asked about.
  final AssignSubject? subject;
  final DebtEntry? entry;

  /// Whether it may have been saved, though the form does not say so.
  final ValueChanged<bool>? onMayBeSaved;

  @override
  State<DebtFormScreen> createState() => _DebtFormScreenState();
}

class _DebtFormScreenState extends State<DebtFormScreen> {
  /// Null until the form is shown.
  TextEditingController? _shownAmount;
  TextEditingController get _amount => _shownAmount ??= TextEditingController(
    text: switch (widget.record?.minor ?? widget.entry?.amount.minor) {
      final minor? => moneyInputText(context, Money(minor, widget.currency)),
      null => '',
    },
  );

  /// Null: the one that fits the debt.
  late DebtKind? _kind = widget.repayment ?? widget.record?.kind;
  late String? _personId = widget.person?.id ?? widget.record?.counterpartyId;

  /// Null: today.
  late LocalDate? _day = widget.record?.date ?? widget.entry?.day;
  late LocalDate? _due = widget.record?.expectedDate;

  /// Null until another one is chosen.
  ({Account? account})? _account;

  /// The balance when the command was sent: the new one can come before the
  /// answer.
  Money? _sentBalance;

  /// Whether the money went to the person, when the transaction says it.
  late final bool? _isGiven = switch (widget) {
    DebtFormScreen(:final subject?) => subject.isExpense,
    DebtFormScreen(:final entry?) => entry.isGiven,
    DebtFormScreen(:final record?) when record.transactionId != null =>
      record.kind.isGiven,
    _ => null,
  };

  /// The amount and the date are those of the transaction.
  late final _isLinked =
      widget.subject != null || widget.record?.transactionId != null;

  List<DebtKind> get _kinds => widget.repayment != null
      ? const []
      : [
          for (final kind in DebtKind.values)
            if (_isGiven == null
                ? widget.record != null || !kind.isRepayment
                : kind.isGiven == _isGiven)
              kind,
        ];

  @override
  void dispose() {
    _shownAmount?.dispose();
    super.dispose();
  }

  Future<void> _handleDelete() async {
    final DebtFormScreen(:data, :currency, :timeZone, :record) = widget;
    final isDeleted = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => DeleteDebtScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          record: record!,
        ),
      ),
    );

    if (isDeleted == true && mounted) {
      closeWith(context, AppLocalizations.of(context).debtDeleted);
    }
  }

  void _handleTransaction(String id) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TransactionScreen(
        data: widget.data,
        currency: widget.currency,
        timeZone: widget.timeZone,
        id: id,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => DebtsDataBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (_, debts) => StreamBuilder(
      stream: widget.data.transactions,
      builder: (context, transactions) => debts == null || !transactions.hasData
          ? ScreenLayout(
              header: BackHeader(title: _title(context)),
              children: [
                AppCard(
                  child: Text(AppLocalizations.of(context).devicesLoading),
                ),
              ],
            )
          : _buildForm(
              context,
              debts,
              transactions.requireData
                  .where((one) => one.id == widget.record?.transactionId)
                  .firstOrNull,
            ),
    ),
  );

  String _title(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return widget.subject != null
        ? texts.debtOfTransaction
        : widget.record != null
        ? texts.debtEdit
        : widget.repayment != null
        ? texts.debtRepayment
        : texts.debtNew;
  }

  /// [transaction] is that of the record.
  Widget _buildForm(
    BuildContext context,
    DebtsData debts,
    AccountTransaction? transaction,
  ) {
    final texts = AppLocalizations.of(context);
    final DebtFormScreen(:data, :currency, :record, :subject) = widget;
    final today = dayOf(debts.shown.now);
    final people = [
      for (final person in debts.people)
        if (!person.isArchived) person,
    ];
    final person = people.where((one) => one.id == _personId).firstOrNull;
    final owner = record == null ? null : debts.person(record.counterpartyId);
    // There is no field for another one, or the record cannot leave this one.
    final gone = person == null && widget.person != null
        ? widget.person
        : owner != null && owner.isArchived
        ? owner
        : null;
    final isOffline = debts.shown.offlineSince != null;

    final own = record != null && record.counterpartyId == _personId
        ? _signed(record.kind, record.minor)
        : 0;
    // Also while the person is in the archive.
    final balance = switch (_personId) {
      null => Money(0, currency),
      final id => _sentBalance ?? debts.balanceOf(id, currency),
    };
    final without = Money(balance.minor - own, currency);
    final kinds = _kinds;
    // What is shown does not change when somebody is chosen in the form, unless
    // the direction of the money is known.
    final kind =
        _kind ??
        _fitting(
          kinds,
          widget.person == null && _isGiven == null
              ? Money(0, currency)
              : without,
        );

    final amount = subject?.amount ?? AmountField.parse(_amount.text, currency);
    final hasAmount = amount != null && amount.minor > 0;
    final day = subject?.transaction.occurredOn ?? _day ?? today;
    final isFuture = !_isLinked && day.compareTo(today) > 0;
    final due = kind.isRepayment ? null : _due;
    final becomes = Money(
      without.minor + _signed(kind, amount?.minor ?? 0),
      currency,
    );
    final turns = DebtChange.turns(balance, becomes);

    final accounts = [
      for (final account in debts.shown.accounts)
        if (account.isPrimary) account,
    ];
    final account = _isLinked || record != null
        ? null
        : switch (_account) {
            (:final account) => account,
            null =>
              widget.entry?.account ??
                  accounts
                      .where((one) => one.type == AccountType.everyday)
                      .firstOrNull ??
                  accounts.firstOrNull,
          };
    final isAccountGone =
        account != null && accounts.every((one) => one.id != account.id);

    final isUnchanged =
        record != null &&
        kind == record.kind &&
        _personId == record.counterpartyId &&
        due == record.expectedDate &&
        (_isLinked || amount?.minor == record.minor && day == record.date);
    // The record can change, but it cannot be deleted.
    final isInArchive =
        transaction != null &&
        debts.shown.accounts.every((one) => one.id != transaction.accountId);
    final isOff = !debts.isOn;
    final missing = isOffline
        ? texts.connectionNeeded
        : gone != null
        ? debts.person(gone.id) == null
              ? texts.debtPersonDeletedText
              : texts.debtPersonArchivedText
        : !hasAmount
        ? texts.thresholdMissing
        : person == null
        ? texts.debtWhoMissing
        : isFuture
        ? texts.debtFutureMissing
        : isAccountGone
        ? texts.entryAccountMissing
        : isUnchanged
        ? texts.planUnchanged
        : null;

    return CommandForm(
      // An edit was refused only until the person was back.
      key: record == null ? null : ValueKey(gone == null),
      data: data,
      command: missing != null
          ? null
          : (id) => record != null
                ? EditDebtRecord(
                    id,
                    recordId: record.id,
                    counterpartyId: person!.id,
                    kind: kind,
                    amount: _isLinked ? null : amount,
                    date: _isLinked ? null : day,
                    expectedDate: due,
                  )
                : RecordDebt(
                    id,
                    counterpartyId: person!.id,
                    kind: kind,
                    amount: amount!,
                    date: day,
                    expectedDate: due,
                    transactionId: subject?.transaction.id,
                    accountId: account?.id,
                    expectStatus: subject?.itemId == null
                        ? null
                        : ExpectedStatus.waiting,
                  ),
      missing: isOff ? texts.moduleOff(texts.debts) : missing,
      moduleOff: isOff ? [DebtsOffBlock(data: data)] : null,
      header: (_) => BackHeader(
        title: _title(context),
        subtitle: widget.person == null || isOff
            ? null
            : balance.minor == 0
            ? widget.person!.name
            : debtNamedText(context, widget.person!.name, balance),
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: _isLinked || record != null
          ? texts.save
          : turns && !isOff
          ? texts.debtRecordAmount(moneyText(context, amount!))
          : texts.debtRecordAction,
      runningLabel: texts.saving,
      fieldErrors: {'amount': texts.amountRefused},
      finalRefusal: (error) => _refusal(texts, error, owner),
      unconfirmedText: record == null ? texts.splitUnconfirmed : null,
      unconfirmedLeave: record != null
          ? null
          : (_) => LeaveFormScreen(
              warning: texts.debtLeaveWarning,
              text: texts.debtLeaveWarningText,
            ),
      onSubmit: () {
        setState(() => _sentBalance = balance);
        widget.onMayBeSaved?.call(true);
      },
      onFailed: ({required isUnconfirmed}) {
        if (!isUnconfirmed) setState(() => _sentBalance = null);
        widget.onMayBeSaved?.call(isUnconfirmed);
      },
      onDone: subject != null
          ? () => Navigator.of(context).pop(true)
          : () => closeWith(context, texts.debtSaved, true),
      secondary: record == null || subject != null || isOff
          ? null
          : ({required mayBeApplied}) => TextButton(
              onPressed: mayBeApplied || isOffline || isInArchive
                  ? null
                  : _handleDelete,
              style: controlStyle(
                Theme.of(context).colorScheme,
                content: Theme.of(context).colorScheme.error,
              ),
              child: Text(texts.debtDelete),
            ),
      builder: (errorOf, _) => [
        if (isOffline) OfflineMark(shown: debts.shown),
        if (gone != null) ..._whatNow(texts, gone, debts),
        if (subject != null)
          SubjectBlock(subject: subject)
        else if (_isLinked)
          _Amount(amount: amount!, kind: kind)
        else
          SunBlock(
            child: AmountField(
              label: widget.repayment == null
                  ? texts.entryAmount
                  : debtKindText(texts, kind),
              controller: _amount,
              currency: currency,
              isLarge: true,
              autofocus: record == null && widget.entry == null,
              error: errorOf('amount'),
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
            ),
          ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              if (kinds.isNotEmpty)
                ChipField(
                  label: texts.debtWhat,
                  chips: [
                    for (final one in kinds)
                      Chip(
                        label: debtKindText(texts, one),
                        isSelected: one == kind,
                        onTap: () => setState(() => _kind = one),
                      ),
                  ],
                ),
              if (widget.person == null)
                WhoField(
                  data: data,
                  people: people,
                  value: _personId,
                  error: _personId != null && person == null
                      ? texts.debtPersonGone
                      : null,
                  onChanged: (person) => setState(() => _personId = person.id),
                ),
              if (!_isLinked)
                DateField(
                  label: texts.entryWhen,
                  value: day,
                  today: today,
                  error: isFuture ? texts.debtFuture : null,
                  onChanged: (day) => setState(() => _day = day),
                ),
              if (!_isLinked && record == null)
                _AccountChoice(
                  label: kind.isGiven
                      ? texts.debtFromAccount
                      : texts.debtToAccount,
                  accounts: accounts,
                  value: account,
                  error: isAccountGone ? texts.entryAccountGone : null,
                  onChanged: (account) =>
                      setState(() => _account = (account: account)),
                ),
              if (!kind.isRepayment)
                _DueField(
                  isMine: !kind.isGiven,
                  value: due,
                  today: today,
                  onChanged: (day) => setState(() => _due = day),
                ),
            ],
          ),
        ),
        // Next to the button, whatever the size of the font (AC-105).
        if (person != null &&
            hasAmount &&
            !isUnchanged &&
            debts.shown.feed != null)
          if (turns)
            DebtChange(name: person.name, was: balance, becomes: becomes)
          else
            AppCard(
              child: DebtChange(
                name: person.name,
                was: balance,
                becomes: becomes,
              ),
            ),
        if (isInArchive)
          WarningBlock(tone: Tone.info, title: texts.debtInArchive),
        if (transaction != null && subject == null)
          TextButton(
            onPressed: () => _handleTransaction(transaction.id),
            child: Text(texts.debtCorrect, textAlign: TextAlign.center),
          ),
      ],
    );
  }

  /// Nothing can be recorded with the [person] whom the form is about.
  List<Widget> _whatNow(
    AppLocalizations texts,
    Counterparty person,
    DebtsData debts,
  ) {
    final Counterparty(:id, :name) = person;
    final isArchived = debts.person(id) != null;

    return [
      Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.warn,
          title: isArchived
              ? widget.record == null
                    ? texts.debtPersonArchived(name)
                    : texts.debtPersonInArchive(name)
              : texts.debtPersonDeleted(name),
        ),
      ),
      if (isArchived)
        RestoreButton(
          data: widget.data,
          kind: ArchivedKind.counterparty,
          id: id,
          name: name,
          label: texts.archiveRestore,
          done: texts.personRestored,
          isOffline: debts.shown.offlineSince != null,
        )
      else
        SecondaryButton(
          label: texts.back,
          onPressed: () => Navigator.of(context).pop(),
        ),
    ];
  }

  /// Above zero the person owes the user more.
  static int _signed(DebtKind kind, int minor) => kind.isGiven ? minor : -minor;

  /// A repayment when there is a debt the other way, else one more of the same.
  static DebtKind _fitting(List<DebtKind> kinds, Money balance) =>
      kinds.firstWhere(
        (kind) =>
            kind.isRepayment &&
            balance.minor != 0 &&
            balance.isNegative == kind.isGiven,
        orElse: () => kinds.firstWhere(
          (kind) => kind.isGiven != balance.isNegative,
          orElse: () => kinds.first,
        ),
      );

  /// [owner] is the person of the record.
  static Widget? _refusal(
    AppLocalizations texts,
    DomainError error,
    Counterparty? owner,
  ) => switch (error.code) {
    DomainErrorCode.invalidPayload
        when '${error.params['field']}'.startsWith('payload.amount') =>
      null,
    // This device does not know it yet.
    DomainErrorCode.invalidPayload
        when owner != null && error.params['field'] == 'payload.recordId' =>
      Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.warn,
          title: texts.debtPersonInArchive(owner.name),
        ),
      ),
    DomainErrorCode.notFound || DomainErrorCode.invalidPayload => Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: Tone.bad,
        title: texts.debtRefused,
        text: texts.debtRefusedText,
      ),
    ),
    _ => null,
  };
}

/// Of the transaction, which is corrected on its own screen.
class _Amount extends StatelessWidget {
  const _Amount({required this.amount, required this.kind});

  final Money amount;
  final DebtKind kind;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                debtKindText(AppLocalizations.of(context), kind),
                style: textTheme.bodyLarge,
              ),
              MainNumber(amount: amount, style: textTheme.displayMedium),
            ],
          ),
        );
      },
    ),
  );
}

/// An account whose balance changes, or none.
class _AccountChoice extends StatelessWidget {
  const _AccountChoice({
    required this.label,
    required this.accounts,
    required this.value,
    required this.error,
    required this.onChanged,
  });

  static const _none = '';

  final String label;
  final List<Account> accounts;

  /// Null: none.
  final Account? value;
  final String? error;
  final ValueChanged<Account?> onChanged;

  Future<void> _handleTap(BuildContext context) async {
    final texts = AppLocalizations.of(context);
    final byId = {for (final account in accounts) account.id: account};
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: label,
          values: [...byId.keys, _none],
          selected: value?.id ?? _none,
          hasSearch: false,
          labelOf: (id) => byId[id]?.name ?? texts.debtNoAccount,
          noteOf: (_, id) => switch (byId[id]?.type) {
            AccountType.everyday => texts.accountEverydayNote,
            AccountType.savings => texts.accountSavingsNote,
            null => texts.debtNoAccountNote,
          },
        ),
      ),
    );

    if (chosen != null && context.mounted) onChanged(byId[chosen]);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return LabeledField.choice(
      label: label,
      value: value?.name ?? texts.debtNoAccount,
      hint: value == null ? texts.debtNoAccountNote : null,
      error: error,
      onTap: () => _handleTap(context),
    );
  }
}

/// When the money is expected back, if that is known.
class _DueField extends StatelessWidget {
  const _DueField({
    required this.isMine,
    required this.value,
    required this.today,
    required this.onChanged,
  });

  final bool isMine;
  final LocalDate? value;
  final LocalDate today;
  final ValueChanged<LocalDate?> onChanged;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateField(
          label: isMine ? texts.debtBackByMe : texts.debtBackToMe,
          value: value,
          today: today,
          empty: texts.debtNoDate,
          onChanged: onChanged,
        ),
        if (value != null)
          TextButton(
            onPressed: Locked.of(context) ? null : () => onChanged(null),
            child: Text(texts.debtRemoveDate),
          ),
      ],
    );
  }
}
