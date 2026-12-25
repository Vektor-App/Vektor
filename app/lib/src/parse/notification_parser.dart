import 'package:vektor_core/vektor_core.dart';

import 'amount_text.dart';
import 'bank_reading.dart';
import 'bank_text.dart';
import 'bank_words.dart';
import 'one_time_code.dart';
import 'template_draft.dart';
import 'template_preview.dart';

/// Applies the rules of a template to a text. The rules can be hostile, so this
/// runs only in a `ParseRunner` (D-12).
///
/// A wrong amount is worse than none, so a text is read only when everything in
/// it is understood: every word is one of the bank (`bank_words.dart`) or of
/// the template, and every number is taken by a rule or is a date, a time or a
/// card. Only the name of a shop can be anything.
abstract final class NotificationParser {
  /// Null when something is not clear. The amounts are in the [currency] of the
  /// account. [postedOn] is the day when the notification came: one with a later
  /// date is a reminder. Null when the day is not known, as of a sample.
  static ParsedNotification? parse(
    NotificationTemplate template,
    String text,
    Currency currency, {
    LocalDate? postedOn,
  }) {
    final reading = _Reading.of(template, text);
    if (reading == null ||
        reading.hasMore ||
        reading.unknown.isNotEmpty ||
        postedOn != null && reading.text.hasDateAfter(postedOn)) {
      return null;
    }

    final amount = _money(reading.amount, currency);
    if (amount == null || amount.minor == 0) return null;

    final balance = reading.balance;
    final left = balance == null ? null : _money(balance, currency);
    // `Balance - 1.00`: a minus, or only a dash.
    if (balance != null &&
        (left == null ||
            balance.sign == null && reading.isAfterDash(balance))) {
      return null;
    }

    final sign = reading.amount.sign ?? _signOf(template, reading);
    if (sign == null) return null;

    final shop = reading.merchant;
    if (shop != null) {
      final before = reading.text.kindBefore(shop);
      // `Payment from Anna` is not an expense, whatever the words say.
      if (before == (sign < 0 ? WordKind.from : WordKind.to)) return null;
      if (before != WordKind.from &&
          reading.amount.sign == null &&
          topUp.hasMatch(reading.rest)) {
        return null;
      }
    }

    return ParsedNotification(
      amount: sign < 0 ? Money(0, currency) - amount : amount,
      isHold: _has(template.holdIf, reading.text.plain),
      merchant: shop == null
          ? null
          : _name(reading.text.plain.substring(shop.start, shop.end)),
      balance: left != null && balance!.sign == -1
          ? Money(0, currency) - left
          : left,
      balanceKind: template.balanceKind,
    );
  }

  /// What the template finds in a sample, and if it does not read it, why. In
  /// the first of the [currencies] that the sample has.
  static SamplePreview preview(
    NotificationTemplate template,
    String text,
    List<Currency> currencies,
  ) {
    final bank = BankText.of(text);
    if (bank == null) {
      return SamplePreview(text: text, reason: UnreadReason.tooLong);
    }

    final plain = bank.plain;
    if (skips(template, text)) {
      return SamplePreview(text: plain, reason: UnreadReason.skipped);
    }
    if (notDone.firstMatch(plain) case final match?) {
      return SamplePreview(
        text: plain,
        reason: UnreadReason.notDone,
        word: match[0],
      );
    }

    final reading = _Reading.of(template, text);
    if (reading == null) {
      return SamplePreview(
        text: plain,
        reason: bank.take(template.amount, 'amount', isBalance: false) == null
            ? UnreadReason.noAmount
            : UnreadReason.unclear,
      );
    }

    final parsed = [
      for (final currency in currencies) ?parse(template, text, currency),
    ].firstOrNull;
    final expense = _found(
      template.expenseIf,
      withoutPhrases(reading.rest, WordKind.income),
    );
    final income = _found(template.incomeIf, reading.rest);
    final UnreadReason? reason;
    if (parsed != null) {
      reason = null;
    } else if (reading.unknown.isNotEmpty) {
      reason = UnreadReason.unknownWords;
    } else if (reading.hasMore) {
      reason = UnreadReason.otherNumbers;
    } else if (currencies.every(
      (currency) => reading.amount.currencies?.contains(currency.code) == false,
    )) {
      reason = UnreadReason.otherCurrency;
    } else if (reading.amount.sign == null &&
        _signOf(template, reading) == null &&
        currencies.any(
          (currency) => (_money(reading.amount, currency)?.minor ?? 0) != 0,
        )) {
      reason = expense == null || income == null
          ? UnreadReason.noSign
          : UnreadReason.contradiction;
    } else {
      reason = UnreadReason.unclear;
    }

    return SamplePreview(
      text: plain,
      parsed: parsed,
      reason: reason,
      expense: reason == UnreadReason.contradiction ? expense : null,
      income: reason == UnreadReason.contradiction ? income : null,
      words: switch (reason) {
        UnreadReason.unknownWords => _once(reading.unknown),
        UnreadReason.noSign
            when canBeExpense(reading.rest) || canBeIncome(reading.rest) =>
          _once([
            for (final word in wordsOf(reading.rest))
              if (word.kind == WordKind.neutral && !word.text.contains(' '))
                word.text,
          ]),
        _ => const [],
      },
      marks: [reading.amount.span, ?reading.merchant, ?reading.balance?.span]
        ..sort((a, b) => a.start.compareTo(b.start)),
      shop: reason == UnreadReason.unknownWords
          ? TemplateDraft.markShop(template, text)
          : null,
    );
  }

  static List<String> _once(List<String> words) {
    final once = <String, String>{};
    for (final word in words) {
      once.putIfAbsent(word.toLowerCase(), () => word);
    }

    return [...once.values];
  }

  /// Whether the [text] is not about a transaction, such as one with a code.
  static bool skips(NotificationTemplate template, String text) =>
      hasOneTimeCode(text) || _has(template.skipIf, plainBankText(text));

  /// The words of the [text] because of which it is not read: the user can add
  /// them to the template.
  static List<String> unknownWords(
    NotificationTemplate template,
    String text,
  ) => _Reading.of(template, text)?.unknown ?? const [];

  /// What a [rule] has found. Null also when that is nothing that can be shown.
  static String? _found(String? rule, String text) {
    final found = rule == null ? null : ruleRegExp(rule).firstMatch(text)?[0];

    return found == null || found.trim().isEmpty ? null : found.trim();
  }

  static bool _has(String? rule, String text) =>
      rule != null && ruleRegExp(rule).hasMatch(text);

  /// Without the sign. Null in another currency.
  static Money? _money(BankNumber number, Currency currency) =>
      number.currencies?.contains(currency.code) == false
      ? null
      : parseAmountText(number.text, currency);

  /// Of an amount without its own sign: by the words, which all have to say the
  /// same.
  static int? _signOf(NotificationTemplate template, _Reading reading) {
    final rest = reading.rest;
    final isExpense = _has(
      template.expenseIf,
      withoutPhrases(rest, WordKind.income),
    );
    final isIncome = _has(template.incomeIf, rest);

    if (isExpense && !isIncome && canBeExpense(rest)) return -1;
    if (isIncome && !isExpense && canBeIncome(rest)) return 1;

    return null;
  }

  /// One line, not longer than the server takes.
  static String? _name(String text) {
    final name = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (name.isEmpty) return null;
    if (name.length <= maxNameLength) return name;

    // Not half of a character.
    final last = name.codeUnitAt(maxNameLength - 1);
    final isHalf = last >= 0xD800 && last < 0xDC00;

    return name.substring(0, isHalf ? maxNameLength - 1 : maxNameLength).trim();
  }
}

/// What the rules of a template take from a text, and what is left of it.
class _Reading {
  _Reading._(
    this.text,
    this.amount,
    this.balance,
    this.merchant,
    this.rest, {
    required this.hasMore,
    required this.unknown,
  });

  /// Null when there is no clear amount, or the text says that the money has
  /// not moved.
  static _Reading? of(NotificationTemplate template, String text) {
    final bank = BankText.of(text);
    if (bank == null || notDone.hasMatch(bank.plain)) return null;

    final amount = bank.take(template.amount, 'amount', isBalance: false);
    if (amount == null) return null;

    // What is not clear stays, and then the text is not read.
    final balance = switch (template.balance) {
      null => null,
      final rule => bank.take(rule, 'balance', isBalance: true),
    };
    final merchant = switch (template.merchant) {
      null => null,
      final rule => bank.takeMerchant(
        rule,
        inAnyCase: template.merchantInAnyCase,
      ),
    };
    final (text: rest, :hasMore) = bank.without([
      amount.span,
      ?balance?.span,
      ?merchant,
    ]);
    final words = wordsOf(rest).toList();
    // `Left after the payment 5.00`: the only number is not the amount.
    if (balance == null &&
        words.any(
          (word) =>
              word.kind == WordKind.balance || word.kind == WordKind.after,
        )) {
      return null;
    }

    final known = {for (final word in template.knownWords) word.toLowerCase()};

    return _Reading._(
      bank,
      amount,
      balance,
      merchant,
      rest,
      hasMore: hasMore,
      unknown: [
        for (final word in words)
          if (word.kind == null && !known.contains(word.text.toLowerCase()))
            word.text,
      ],
    );
  }

  final BankText text;
  final BankNumber amount;
  final BankNumber? balance;
  final Span? merchant;

  /// The text without what is taken.
  final String rest;

  /// Whether there are other numbers or pictures.
  final bool hasMore;
  final List<String> unknown;

  bool isAfterDash(BankNumber number) =>
      RegExp(r'[-–−] ?$').hasMatch(text.plain.substring(0, number.span.start));
}
