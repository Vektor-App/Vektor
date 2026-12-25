import 'bank_text.dart';

/// Whether the [text] has a code to confirm something with. Such a text is not
/// kept, whatever the template says. The code of a payment that has been made,
/// such as `Auth code 123456`, is not one.
bool hasOneTimeCode(String text) => _oneTimeCode.hasMatch(plainBankText(text));

const _number = r'(?<![\d.,*•+])(?:\d{4,8}|\d{3}[ -]\d{3})(?![.,]?\d)';
const _word =
    '(?<!(?:auth|authori[sz]ation|approval|mcc|merchant|promo|zip|postal|'
    r'reference|ref|авторизации|промо)[ -]?)'
    r'(?<![\p{L}\d])(?:passcode|otp|codes?|password|passwort|tan|pin|'
    r'код[а-я]{0,2}|парол[а-яь]{1,2}|kod(?:u|em)?|hasło|hasłem|hasła)'
    r'(?![\p{L}\d])(?! (?:авториз|autoryz|mcc|мсс))';
const _between = r'[^\d\n.]{0,40}';

final _oneTimeCode = RegExp(
  '$_word$_between\\n?$_between$_number|$_number$_between$_word',
  caseSensitive: false,
  unicode: true,
);
