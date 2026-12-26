import 'amount_text.dart';
import 'bank_text.dart';

/// Whether the [text] has a one-time code: it is not kept, whatever the template
/// says. When that is not clear, it has one. A number that says what it is, such
/// as an amount or the code of a payment that has been made, is none.
bool hasOneTimeCode(String text) {
  final plain = plainBankText(text);
  final hasAmount = _amount.hasMatch(plain);
  final withoutAmounts = plain.replaceAll(_amount, ' ');
  var rest = withoutAmounts.replaceAll(_otherCode, ' ');
  if (hasAmount) rest = rest.replaceAll(_warning, ' ');

  if (!_secret.hasMatch(rest)) {
    rest = rest.replaceAll(_codeOfPayment, ' ');
    if (hasAmount) rest = rest.replaceAll(_authorization, ' ');
    if (_done.hasMatch(rest)) rest = rest.replaceAll(_blik, ' ');
  }

  return _newPin.hasMatch(withoutAmounts) ||
      _ofVerb.hasMatch(rest) ||
      _afterPurpose.hasMatch(rest) ||
      _password.hasMatch(rest) ||
      _word.hasMatch(rest) && _number.hasMatch(rest) ||
      _withLetters
          .allMatches(rest)
          .any((found) => _mixed.hasMatch(found[1] ?? found[2]!));
}

// Every repetition has a limit, so that no text can take long.

const _start = r'(?<![\p{L}\d])';
const _end = r'(?![\p{L}\d])';

/// The words for a code that can also be of something else.
const _code =
    '(?:codes?|kod(?:u|em|y)?|c[oó]digos?|'
    'код(?:а|у|ом|е|ы|ов|ам|ами|ах|и|і|ів)?)$_end';

const _pin = '(?:pin|tan|пин|пін)';
const _codeWord =
    '$_start(?:$_code|(?:passcodes?|otp(?! bank)|passwords?|passwort|kennwort|'
    '(?:sicherheits|bestätigungs|freigabe|verifizierungs|aktivierungs|zugangs|'
    'einmal|login|sms)-?(?:codes?|passwort|kennwort|pin|tan)|'
    '(?:m|sms|push|chip|photo)-?tan|sms-?kod(?:u|em|y)?|'
    '(?:activation|verification|security|access) number|'
    'número de (?:activación|verificación|seguridad|acceso)|'
    '$_pin de (?:un solo uso|seguridad|acceso|verificación)|'
    r'парол\p{L}{1,3}|hasł(?:o|a|u|em)|clave|contraseña)'
    '$_end|'
    // A shop can have such a name too.
    '(?:your|ihre?|twój|ваш|tu|su|one-time) $_pin$_end|'
    '$_pin ?(?:[:=]|(?:is|ist|lautet|to|es|це|это) )|'
    r'(?:pin|tan) (?=\d{4,8}(?!\d)(?! (?!(?:to|for|für|zur|do|aby|is) )\p{L})))';

const _digits =
    r'(?<![\d.,*•+/:])(?:\d{4,8}|\d{3}[ -]\d{3})(?![.,/:-]?\d)(?!\p{L})';

/// The number after a word that says of what it is.
const _own = r'(?:[ .:#№-]{1,4}[a-z\d]{0,12}\d[a-z\d]{0,12})?';

RegExp _rule(String rule) => RegExp(rule, caseSensitive: false, unicode: true);

final _word = _rule(_codeWord);
final _number = _rule(_digits);

const _sum = r"(?<![\d.,])\d{1,12}(?:[ .,'’]\d{3}(?!\d)){0,4}(?:[.,]\d{1,3})?";
final _amount = RegExp(
  // The currency of the next number is not of this one.
  '$_sum ?$currencyPattern(?! ?\\d)|(?<!\\d ?)$currencyPattern ?$_sum(?!\\d)',
  unicode: true,
);

final _otherCode = _rule(
  '$_start(?:(?:qr|bar|штрих|promo|промо|discount|coupon|referral|zip|postal|cash-?back|mandate|'
  r'post|поштов\p{L}{2}|почтов\p{L}{2}|[mм][cс][cс]|merchant|sort|swift|bic|'
  'country|currency|product|item|tax|error)[ -]?$_code|'
  'za $_code|категор\\p{L}{1,4} (?:з|із|с) $_code|'
  '$_code (?:qr|[mм][cс][cс]|swift|bic|pocztow|rabatow|promoc|kreskow|terminal|'
  'operator|(?:de )?descuento|de comercio|'
  'produkt|towar|kraj|walut|błęd|товар|терм[иі]нал|стран|валют|магазин|категор|квитанц|чек|postal|'
  r'de barras|de producto|de mandato)\p{L}{0,8})'
  '$_own|'
  '$_start(?:at|bei) (?:code|pin|tan|password|clave)$_end|'
  r'(?:card|karte|kart[aąyę]|tarjeta|карт\p{L}{1,2})[ .:#№]{0,3}\d{4}(?!\d)|'
  r'\d{1,2}\.? \p{L}{3,10}\.? 20\d\d(?!\d)',
);

/// "Never share your PIN" at the end of a payment, not "this code".
final _warning = _rule(
  '$_start(?:never|do not|don.?t|не|nie|никому|нікому|nikomu|nicht|nunca) '
  r'(?:(?!this|этот|цей|tego|ten|diesen|este)[^.\d\n]){0,60}?'
  '$_start(?:$_code|passwords?|парол\\p{L}{1,3}|hasła|passwort|'
  'contraseña|clave|$_pin)$_end(?![ :-]{1,3}\\d)',
);

/// Of a code that is still to be used.
final _secret = _rule(
  '$_start(?:verification $_code|'
  'never|do not|don.?t|никому|нікому|nikomu|nie podawaj|niemand|'
  'nicht weiter|nadie|no l[oa] compart|не (?:сообщ|повідомл|говор|передав|каж)|'
  'valid|expires?|minut|минут|хвилин|ważn[aey]|действ(?:ует|ител)|дійсн|gültig|'
  'válid|caduca|'
  '(?:to|для|aby|żeby|um|para|чтобы|щоб) (?:confirm|verif|log|sign|authori|'
  'complete|подтв|підтв|вход|войти|увійти|оплат|potwierdz|zalog|die |das )|'
  'for (?:the |your |a )?(?:payment|purchase|transaction|login)|'
  'do (?:potwierdz|logow|płatn|transakc|operac|autoryz)|'
  r'(?:your|ваш|twój|ihre?|tu|su) (?:\p{L}{2,14}[ -]){0,2}'
  '$_code)',
);

final _codeOfPayment = _rule(
  '$_start(?:(?:auth|appr|approval|ref|reference|авт|transaction|operation|'
  'order|trx)[. -]{0,2}'
  '$_code|$_code (?:de )?'
  r'(?:операц|транзакц|operac|transac|transakc|referenc)\p{L}{1,4}|'
  // What the sender of a transfer has written.
  '(?:призначенн|назначени)\\p{L}(?: платеж\\p{L})?: ?$_code(?= \\d)|'
  'парол\\p{L}{1,3} от wi-?fi$_end|'
  // The number of a store or of an order.
  '(?<!$_code )(?:terminal|ref|rrn|order|invoice|receipt|store|shop|no|nr|'
  r'терм[иі]нал|заказ|замовлення|чек|магазин|zamówieni|faktur|bestellung|'
  r'rechnung|pedido|recibo)\p{L}{0,4}(?=[ .:#№-]{1,4}\d))'
  '$_own',
);

/// Of a payment that has been made, or to make one: that has a colon.
final _authorization = _rule(
  '$_start(?:authori[sz]ation $_code|'
  '$_code (?:de )?(?:авториз|autoryz|autoriz)\\p{L}{2,6}$_end'
  '(?! (?:операц|транзакц|плат|покуп|оплат|transak|operac|płatn)))(?! ?:)$_own',
);

final _blik = _rule('$_start(?:blik $_code|$_code blik)$_own');
final _done = _rule('$_start(?:zrealizowan|wykonan|zapłacon|pobran)');

const _useNumber =
    '$_start(?:use|enter|type|введіть|введите|вкажіть|укажите|используйте|'
    'використайте|wpisz|podaj|użyj|geben sie|verwenden sie|introduce|'
    'introduzca|ingresa|ingrese|usa|utilice) '
    '(?:[^.\\d\\n]{0,20} )?$_digits';

/// `Use 482913 to confirm`, `Enter 482913 on the website to confirm`.
final _ofVerb = _rule(
  '$_useNumber,? (?:(?:on|in|на|в|у|na|w|en|auf) [^.\\d\\n]{1,30} )?'
  '(?:to|для|aby|żeby|ein|um|zur|para|чтобы|щоб)$_end',
);

/// `To confirm the payment at Shop.com, enter 482913`.
final _afterPurpose = _rule(
  '$_start(?:to|для|aby|żeby|um|para|чтобы|щоб) [^\\n]{3,80}?[ ,]$_useNumber$_end',
);

/// `PIN of the new card: 7392`: that is not the number of the card.
final _newPin = _rule(
  '$_start(?:pin|пин|пін)$_end[^\\d\\n:.,]{0,30}: ?\\d{4,8}(?!\\d)',
);

/// It can have small letters too, so only after a colon.
final _password = _rule(
  '$_start(?:passwords?|passwort|kennwort|парол\\p{L}{1,3}|hasło|contraseña|clave)'
  r'[^\d\n:]{0,30}: ?(?=[a-z]{0,11}\d)(?=\d{0,11}[a-z])[a-z\d]{4,12}'
  '$_end',
);

/// A code with letters stands next to its word.
final _withLetters = _rule(
  '(?:$_codeWord)[ :=—–-]{0,4}(?:(?:is|to|jest|es|ist|lautet|це|это|nr|no)[ :.]'
  '{1,2})?((?=[a-z]{0,9}\\d)[a-z\\d]{4,10})$_end|'
  '$_start((?=[a-z]{0,9}\\d)[a-z\\d]{4,10})[ :—–-]{1,3}(?:\\p{L}{1,12}[ -]){0,4}$_codeWord',
);
final _mixed = RegExp(r'^(?=.*\d)(?=.*[A-Z])[A-Z\d]+$');
