import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../day_text.dart';
import '../history/history_road.dart';
import '../money_text.dart';

/// `every period, on the 5th`.
String frequencyText(
  BuildContext context,
  MandatoryPayment payment,
  LocalDate today,
) {
  final texts = AppLocalizations.of(context);
  final MandatoryPayment(:frequency, :to) = payment;
  String day(int day) => texts.payoutDayOf('$day');
  String text(LocalDate date) => dayText(context, date, today: today);

  return [
    switch (frequency) {
      EveryPeriod(day: final of) => texts.paymentEveryPeriodOn(day(of)),
      EveryNPeriods(:final periods, day: final of) =>
        texts.paymentEveryPeriodsOn(periods, day(of)),
      OnceAYear(:final month, day: final of) => texts.paymentOnceAYearOn(
        // Any leap year, which is not shown.
        dayText(
          context,
          LocalDate(2000, month, of),
          today: LocalDate(2000, 1, 1),
        ),
      ),
      SpecificDates(:final dates) => texts.paymentDatesOn(
        ([...dates]..sort()).map(text).join(', '),
      ),
    },
    if (to != null) texts.paymentUntilOn(text(to)),
  ].join(', ');
}

/// `Mar 9, 2027, every year` or `July 2027`.
String eventText(BuildContext context, YearlyEvent event, LocalDate today) {
  final YearlyEvent(:date, :month, :repeats) = event;
  final day = date == null
      ? monthText(context, month!)
      : dayText(context, date, today: today);

  return repeats ? AppLocalizations.of(context).eventEachYear(day) : day;
}

/// `July 2027`.
String monthText(BuildContext context, LocalDate month) =>
    DateFormat.yMMMM(Localizations.localeOf(context).toLanguageTag())
        .format(DateTime.utc(month.year, month.month));

/// The day of an event, only `July` when no more is known.
String occurrenceText(
  BuildContext context,
  YearlyEvent? event,
  LocalDate occurrence, {
  required LocalDate today,
}) => event?.month == null
    ? dayText(context, occurrence, today: today)
    : DateFormat(
        'LLLL',
        Localizations.localeOf(context).toLanguageTag(),
      ).format(DateTime.utc(occurrence.year, occurrence.month));

/// Null without [data].
String? planDataName(AppLocalizations texts, PlanItemData? data) =>
    switch (data) {
      MandatoryPayment(:final name) ||
      YearlyEvent(:final name) ||
      Goal(:final name) => name,
      Cushion() => texts.savingsCushion,
      IncomeSchedule() => texts.payoutDay,
      ExpectedIncome() => texts.incomeExpected,
      EverydaySpending() => texts.payoutEveryday,
      PeopleLine() => texts.payoutLine,
      ReserveAccount() => texts.breakdownReserve,
      Priorities() => texts.priorities,
      null => null,
    };

/// What an item says, without its name. Nothing for the order of priorities: that
/// is `orderText`.
String planDataText(
  BuildContext context,
  PlanItemData data,
  List<Account> accounts,
  LocalDate today,
) => _parts(context, data, accounts, today).skip(1).join(', ');

/// Only what is different between [was] and [became]. Null when nothing is, and
/// when one of them is missing.
RoadChange? planDataChange(
  BuildContext context,
  PlanItemData? was,
  PlanItemData? became,
  List<Account> accounts,
  LocalDate today,
) {
  if (was == null || became == null) return null;

  final before = _parts(context, was, accounts, today);
  final after = _parts(context, became, accounts, today);
  // Of one kind, so they have the same parts.
  final changed = [
    for (final (index, part) in before.indexed)
      if (part != after[index]) index,
  ];

  return changed.isEmpty
      ? null
      : (
          was: changed.map((index) => before[index]).join(', '),
          became: changed.map((index) => after[index]).join(', '),
        );
}

/// The first one is the name.
List<String> _parts(
  BuildContext context,
  PlanItemData data,
  List<Account> accounts,
  LocalDate today,
) {
  final texts = AppLocalizations.of(context);
  String account(String id) =>
      accounts.where((account) => account.id == id).firstOrNull?.name ??
      texts.transactionNoAccount;

  return [
    planDataName(texts, data) ?? '',
    ...switch (data) {
      IncomeSchedule(:final day, :final accountId) => [
        texts.payoutDayOf('$day'),
        account(accountId),
      ],
      ExpectedIncome(:final usual, :final cautious) => [
        texts.planIncomeOf(
          moneyText(context, usual.amount()),
          moneyText(context, cautious.amount()),
        ),
      ],
      MandatoryPayment(:final amount, :final accountId) => [
        moneyText(context, amount),
        frequencyText(context, data, today),
        account(accountId),
      ],
      EverydaySpending(:final amount) ||
      PeopleLine(:final amount) => [moneyText(context, amount)],
      YearlyEvent(:final amount) => [
        moneyText(context, amount),
        eventText(context, data, today),
      ],
      ReserveAccount(:final accountId) => [account(accountId)],
      Goal(:final target, :final date, :final contribution, :final accountId) =>
        [
          moneyText(context, target),
          date == null
              ? texts.planPotAsap(moneyText(context, contribution!))
              : texts.planPotBy(dayText(context, date, today: today)),
          account(accountId),
        ],
      Cushion(:final size, :final contribution, :final accountId) => [
        moneyText(context, size),
        texts.potEffect(moneyText(context, contribution)),
        account(accountId),
      ],
      _ => const <String>[],
    },
  ];
}

/// The first [event] on [from] or later. Null when there is none.
LocalDate? nextEvent(YearlyEvent event, LocalDate from) {
  final first = (event.date ?? event.month)!;
  if (first.compareTo(from) >= 0) return first;
  if (!event.repeats) return null;

  LocalDate of(int year) {
    // February 29 is the 28th in a common year.
    final last = DateTime.utc(year, first.month + 1, 0).day;

    return LocalDate(year, first.month, first.day < last ? first.day : last);
  }

  final date = of(from.year);

  return date.compareTo(from) >= 0 ? date : of(from.year + 1);
}

/// [day] of the month after [date], or the last one of a shorter month.
LocalDate inNextMonth(LocalDate date, int day) {
  final last = DateTime.utc(date.year, date.month + 2, 0);

  return LocalDate(last.year, last.month, day < last.day ? day : last.day);
}
