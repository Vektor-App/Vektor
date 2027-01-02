import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../choice_screen.dart';
import '../control.dart';
import '../day_grid.dart';
import '../day_text.dart';
import '../labeled_field.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'date_field.dart';
import 'payment_input.dart';

/// How often a payment is due, and on which day.
class FrequencyFields extends StatelessWidget {
  const FrequencyFields({
    required this.input,
    required this.today,
    required this.firstDay,
    required this.nextPayout,
    required this.onChanged,
    this.from,
    this.onFrom,
    super.key,
  });

  final PaymentInput input;

  /// Of the user.
  final LocalDate today;

  /// Of the current period: a date in a closed one has no effect.
  final LocalDate? firstDay;

  /// The next one that is expected, in the past while it is late.
  final LocalDate? nextPayout;

  /// A new payment begins on this day. Null: it is not a new one.
  final LocalDate? from;
  final VoidCallback onChanged;

  /// It is to begin earlier, so that a date which has passed counts too.
  final ValueChanged<LocalDate>? onFrom;

  void _handleKind(PaymentKind kind) {
    input.kind = kind;
    _handleDaysChanged();
  }

  void _handleMonth(int month) {
    input.month = month;
    _handleDaysChanged();
  }

  void _handleDaysChanged() {
    // Another month may not have it.
    if ((input.day ?? 0) > _days) input.day = _days;
    onChanged();
  }

  /// How many there are to choose from.
  int get _days => switch (input) {
    PaymentInput(kind: PaymentKind.onceAYear, :final month?) => _lastDayOf(
      month,
    ),
    _ => 31,
  };

  /// The [context] of the field.
  Future<void> _handleDay(BuildContext context) async {
    final chosen = await pickDayOfMonth(
      context,
      selected: input.day,
      days: _days,
    );
    if (chosen == null || !context.mounted) return;

    input.day = chosen;
    onChanged();
  }

  /// The date of the current period that has passed and would not count without
  /// a word.
  LocalDate? get _missed {
    final (from, firstDay) = (this.from, this.firstDay);
    // One that begins later was chosen so.
    if (from == null || firstDay == null || from.compareTo(today) > 0) {
      return null;
    }

    final date = input.lastBefore(from);
    if (date == null || date.compareTo(firstDay) < 0) return null;

    // While the payout is late, those after its day are of the next period and
    // are not subtracted now anyway.
    return switch (nextPayout) {
      final payout? when date.compareTo(payout) >= 0 => null,
      _ => date,
    };
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final PaymentInput(:kind, :periods, :month, :day) = input;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final monthName = DateFormat('LLLL', locale);
    final from = this.from;
    final first = from == null ? null : input.firstFrom(from);
    final firstText = first == null
        ? null
        : texts.paymentFirst(dayText(context, first, today: today));
    final missed = _missed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenFields,
      children: [
        ChipField(
          label: texts.paymentHowOften,
          hint: texts.paymentPeriodIs,
          chips: [
            for (final (value, label) in [
              (PaymentKind.everyPeriod, texts.paymentEveryPeriod),
              (PaymentKind.everyNPeriods, texts.paymentEveryPeriods),
              (PaymentKind.onceAYear, texts.paymentOnceAYear),
              (PaymentKind.specificDates, texts.paymentOnDates),
            ])
              Chip(
                label: label,
                isSelected: value == kind,
                onTap: () => _handleKind(value),
              ),
          ],
        ),
        if (kind == PaymentKind.everyNPeriods)
          _NumberField(
            label: texts.paymentEvery,
            from: 2,
            to: maxFrequencyPeriods,
            value: periods,
            textOf: texts.paymentPeriods,
            onChanged: (value) {
              input.periods = value;
              onChanged();
            },
          ),
        if (kind == PaymentKind.onceAYear)
          _NumberField(
            label: texts.paymentMonth,
            from: 1,
            to: 12,
            value: month,
            textOf: (month) => monthName.format(DateTime.utc(2000, month)),
            onChanged: _handleMonth,
          ),
        if (kind == PaymentKind.specificDates)
          _Dates(
            input: input,
            today: today,
            firstDay: firstDay,
            hint: firstText,
            onChanged: onChanged,
          )
        else
          Builder(
            builder: (context) => LabeledField.choice(
              label: texts.paymentDay,
              value: day == null ? texts.choose : texts.payoutDayOf('$day'),
              hint: switch ([
                ?firstText,
                if (day != null && day > 28 && kind != PaymentKind.onceAYear)
                  texts.payoutDayShort,
              ]) {
                [] => null,
                final lines => lines.join('\n'),
              },
              onTap: () => _handleDay(context),
            ),
          ),
        if (missed != null)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.info,
              title: texts.paymentMissed(
                dayText(context, missed, today: today),
              ),
              text: texts.paymentMissedText,
              actions: [
                TextButton(
                  onPressed: Locked.of(context) ? null : () => onFrom!(missed),
                  child: Text(texts.paymentMissedCount),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A number of a list with a search.
class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.label,
    required this.from,
    required this.to,
    required this.value,
    required this.textOf,
    required this.onChanged,
  });

  final String label;
  final int from;
  final int to;
  final int? value;
  final String Function(int value) textOf;
  final ValueChanged<int> onChanged;

  Future<void> _handleTap(BuildContext context) async {
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: label,
          values: [for (var value = from; value <= to; value++) '$value'],
          selected: '$value',
          labelOf: (value) => textOf(int.parse(value)),
        ),
      ),
    );

    if (chosen != null && context.mounted) onChanged(int.parse(chosen));
  }

  @override
  Widget build(BuildContext context) => LabeledField.choice(
    label: label,
    value: switch (value) {
      null => AppLocalizations.of(context).choose,
      final value => textOf(value),
    },
    onTap: () => _handleTap(context),
  );
}

/// The dates of a payment that has no rhythm.
class _Dates extends StatelessWidget {
  const _Dates({
    required this.input,
    required this.today,
    required this.firstDay,
    required this.hint,
    required this.onChanged,
  });

  final PaymentInput input;
  final LocalDate today;
  final LocalDate? firstDay;
  final String? hint;
  final VoidCallback onChanged;

  Future<void> _handleAdd(BuildContext context) async {
    final day = await pickDay(
      context,
      initial: today,
      today: today,
      first: firstDay,
      taken: input.dates,
    );
    if (day == null || !context.mounted) return;

    input.dates = [...input.dates, day]..sort();
    onChanged();
  }

  void _handleDelete(LocalDate date) {
    input.dates = [
      for (final other in input.dates)
        if (other != date) other,
    ];
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isLocked = Locked.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final date in input.dates)
          if (dayText(context, date, today: today) case final text)
            Row(
              children: [
                Expanded(child: Text(text, style: textTheme.bodyLarge)),
                IconButton(
                  onPressed: isLocked ? null : () => _handleDelete(date),
                  tooltip: texts.paymentDateDelete(text),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
        if (hint case final hint?)
          Text(
            hint,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: isLocked ? null : () => _handleAdd(context),
            child: Text(texts.paymentDateAdd),
          ),
        ),
      ],
    );
  }
}

/// February has 29 days in a leap year.
int _lastDayOf(int month) => DateTime.utc(2000, month + 1, 0).day;
