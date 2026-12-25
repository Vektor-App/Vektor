import 'package:vektor_core/vektor_core.dart';

import 'bank_text.dart';

/// An amount as banks write it: `1,684.20`, `1.684,20`, `1 684,20`, `−23.60`.
/// Null when [text] is not clearly one number, or is above the largest amount.
Money? parseAmountText(String text, Currency currency) {
  // The search below is not for a whole text.
  if (text.length > _maxLength) return null;

  final match = _amount.firstMatch(plainBankText(text).trim());
  if (match == null) return null;

  final number = match[2]!;
  final decimalAt = _decimalAt(number, currency.minorDigits);
  final whole = decimalAt == null ? number : number.substring(0, decimalAt);
  final fraction = decimalAt == null ? '' : number.substring(decimalAt + 1);
  final digits = currency.minorDigits;
  if (!_whole.hasMatch(whole)) return null;
  // More digits than the currency has mean something only as zeros: ¥1,234.00.
  if (fraction.length > digits &&
      fraction.substring(digits).contains(RegExp('[^0]'))) {
    return null;
  }

  final minor = BigInt.parse(
    whole.replaceAll(_separator, '') +
        fraction.padRight(digits, '0').substring(0, digits),
  );
  if (minor > BigInt.from(maxAmountMinor)) return null;

  final size = minor.toInt();

  // Not `-size`: on the web that makes a negative zero.
  return Money(match[1] == '' || match[1] == '+' ? size : 0 - size, currency);
}

const _maxLength = 50;

/// The sign, the number, and what the sentence goes on with.
final _amount = RegExp(r"^([+\-−–]?) ?(\d[\d.,'’ ]*?)[.,'’ ]*$");
final _separator = RegExp("[.,'’ ]");

/// Without a separator, or with the same one between all groups. India has two
/// digits in every group but the last.
final _whole = RegExp(
  r"^(?:\d+|(?!0)\d{1,3}(?:([.,'’ ])\d{3})(?:\1\d{3})*|(?!0)\d{1,2}(?:,\d{2})+,\d{3})$",
);

/// Where the fraction of a [number] begins. Null: it has none.
int? _decimalAt(String number, int minorDigits) {
  final last = number.lastIndexOf(RegExp('[.,]'));
  if (last < 0) return null;

  if (number.indexOf(number[last]) < last) return null;

  final digits = number.length - last - 1;

  // `1,684` is a thousand and more, unless the currency has three digits.
  return digits == 3 && minorDigits != 3 ? null : last;
}

/// The sign of the number that begins at [start], also when a currency is
/// between them: `-€5`. Null when there is none, or when it is not clear: the
/// hyphen of `Cafe-24` and the dash of `Cafe - 24` are not signs.
int? signBefore(String text, int start) {
  final sign = _signBefore.firstMatch(text.substring(0, start))?[1];

  return switch (sign) {
    null => null,
    final sign when sign.startsWith('+') => 1,
    _ => -1,
  };
}

/// The currencies that the sign or the name of one can mean. Empty when the
/// sign is not known.
Set<String> currenciesOf(String currency) {
  final code = currency.toUpperCase();

  return currencies.containsKey(code)
      ? {code}
      : _signs[currency.toLowerCase()] ??
            _names.entries
                .where((name) => currency.toLowerCase().startsWith(name.key))
                .firstOrNull
                ?.value ??
            const {};
}

const _signs = {
  '€': {'EUR'},
  '₴': {'UAH'},
  'грн': {'UAH'},
  '₽': {'RUB'},
  'р': {'RUB', 'BYN'},
  'руб': {'RUB', 'BYN'},
  'zł': {'PLN'},
  'zl': {'PLN'},
  'kč': {'CZK'},
  'ft': {'HUF'},
  'lei': {'RON', 'MDL'},
  'лв': {'BGN'},
  'kr': {'SEK', 'NOK', 'DKK', 'ISK'},
  '£': {'GBP', 'GIP', 'EGP', 'FKP', 'SHP'},
  '¥': {'JPY', 'CNY'},
  '₺': {'TRY'},
  '₸': {'KZT'},
  '₪': {'ILS'},
  '₹': {'INR'},
  '₼': {'AZN'},
  '₾': {'GEL'},
  '֏': {'AMD'},
  '₮': {'MNT'},
  '₫': {'VND'},
  '฿': {'THB'},
  '₱': {'PHP', 'CUP'},
  '₦': {'NGN'},
  '₵': {'GHS'},
  '₩': {'KRW', 'KPW'},
  r'$': {
    'USD', 'CAD', 'AUD', 'NZD', 'SGD', 'HKD', 'TWD', 'MXN', 'ARS', 'CLP', //
    'COP', 'UYU', 'BBD', 'BMD', 'BND', 'BSD', 'BZD', 'FJD', 'GYD', 'JMD', //
    'KYD', 'LRD', 'NAD', 'SBD', 'SRD', 'TTD', 'XCD', 'DOP', 'NIO', 'BRL',
  },
};

/// By the beginnings of the names, in the languages of `bank_words.dart`.
const _names = {
  'руб': {'RUB', 'BYN'},
  'грив': {'UAH'},
  'євро': {'EUR'},
  'евро': {'EUR'},
  'euro': {'EUR'},
  'dol': {'USD'},
  'дол': {'USD'},
  'pound': {'GBP'},
  'фунт': {'GBP'},
  'złot': {'PLN'},
  'zlot': {'PLN'},
};

/// A code of ISO 4217, a sign or a name.
final currencyPattern =
    '(?:(?:${currencies.keys.join('|')}|kr|Kr|Kč|Ft|lei|лв|${_anyCase(_written)})'
    r'(?!\p{L})|\p{Sc})';

const _written =
    'eur usd gbp pln uah rub zł zl грн руб р рублей рубля рубль рублях '
    'гривень гривні гривня гривна гривны гривен euro euros евро євро '
    'dollar dollars dolar dolary dolarów доллар доллара долларов долар долари '
    'доларів pound pounds фунт фунта фунтов фунтів złoty złote złotych złotego '
    'zloty zlote zlotych';

/// Not of the codes: `ALL` and `TOP` are also words.
String _anyCase(String words) => [
  for (final word in words.split(' ')) ...{
    word,
    word.toUpperCase(),
    word[0].toUpperCase() + word.substring(1),
  },
].join('|');

final currencyAtStart = RegExp('^ ?($currencyPattern)', unicode: true);
final currencyAtEnd = RegExp(
  '(?<![\\p{L}\\p{N}])($currencyPattern) ?\$',
  unicode: true,
);
final _signBefore = RegExp(
  '([+−] ?|(?<![\\p{L}\\p{N}])[-–])(?:$currencyPattern ?)?\$',
  unicode: true,
);
