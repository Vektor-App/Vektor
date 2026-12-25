/// The [text] as the rules see it: every space is a plain one, the lines stay,
/// and the marks that are not shown are gone.
String plainBankText(String text) =>
    groupedBankText(text).replaceAll(noBreakSpace, ' ');

/// Like [plainBankText], character for character, but the no-break spaces are
/// still seen. Banks use them inside of their amounts, so such a space joins
/// two groups of digits, and a plain one can also part two numbers.
String groupedBankText(String text) => text
    .replaceAll(_unseen, '')
    .replaceAll('\r\n', '\n')
    .replaceAll(_plainSpace, ' ')
    .replaceAll(_otherSpace, noBreakSpace);

const noBreakSpace = '\u00A0';

/// Zero-width spaces, the soft hyphen and the marks of the text direction. The
/// zero-width joiner stays: it is a part of an emoji.
final _unseen = RegExp(
  '[\u0000\u00AD\u200B\u200E\u200F\u202A-\u202E\u2060-\u2069\uFEFF]',
);
final _plainSpace = RegExp(r'[\t\r\v\f]');
final _otherSpace = RegExp(r'[^\S\n ]');

/// Longer texts are not read: a notification is a few lines.
const maxBankTextLength = 2000;
