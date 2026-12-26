import 'package:vektor_core/vektor_core.dart';

import 'statement_text.dart';

/// Whether the [cells] are only names of columns, at least two. They are saved
/// on the server and exported, so one word that is not known here, such as that
/// of a name of a person, is enough for no.
bool areColumnNames(List<String> cells) {
  final names = cells.map(oneLine).where((cell) => cell.isNotEmpty).toList();

  return names.length > 1 && names.every(_isColumnName);
}

bool _isColumnName(String cell) {
  if (_digit.hasMatch(cell)) return false;

  final words = cell
      .split(_notLetters)
      .where((word) => word.isNotEmpty)
      .toList();
  bool isKnown(String word) =>
      _words.contains(word.toLowerCase().replaceAll('ё', 'е'));

  // Bob and Ron are codes of currencies too: only beside a word, `Sum (UAH)`.
  return words.any((word) => word.length > 1 && isKnown(word)) &&
      words.every((word) => isKnown(word) || currencies.containsKey(word));
}

final _digit = RegExp(r'\p{N}', unicode: true);
final _notLetters = RegExp(r"[^\p{L}'’]+", unicode: true);

/// In English, Russian, Ukrainian, Polish and German. Only of what every bank has:
/// nothing that can be a name of a person or of a company.
final _words = {
  ...'date time day text description details merchant payee payer name amount sum '
          'value total debit debits credit credits withdrawal withdrawals '
          'deposit deposits expense expenses income paid money balance currency '
          'fee fees commission tax type kind category status state reference '
          'note notes memo narrative number id rate card account product mcc '
          'code counterparty cashback direction operation transaction purpose '
          'original charged limit of in out and the to from after before at by '
          'running available started completed booking booked posting posted '
          'processing processed payment exchange local period opening closing '
          'net transferwise'
      .split(' '),
  ...'дата время день описание назначение детали контрагент получатель '
          'отправитель плательщик сумма дебет кредит расход расходы приход '
          'доход доходы списание списания списано зачисление зачисления '
          'зачислено поступление поступления остаток баланс сальдо валюта '
          'комиссия комиссии тип вид категория статус состояние номер карта '
          'карты карте счет счета счете счету рублях курс кэшбэк кэшбэка бонусы примечание '
          'комментарий код банк банка операция операции совершения обработки '
          'проводки проведения платеж платежа документ документа транзакции '
          'валюте валюты средств период периода начало конец исходящий '
          'входящий в на с по до после и'
      .split(' '),
  ...'час опис деталі призначення отримувач сума витрати надходження залишок '
          'комісія комісій категорія картка картки рахунок рахунку операція '
          'операції транзакції валюті кінець періоду стан кешбек кешбеку '
          'платежу залишку після і i та'
      .split(' '),
  ...'datum betrag währung buchungstag verwendungszweck'.split(' '),
  ...'data czas opis tytuł szczegóły odbiorca nadawca kontrahent kwota '
          'obciążenia uznania saldo waluta waluty prowizja typ rodzaj kategoria '
          'numer konto konta rachunek rachunku karta karty kurs operacji '
          'transakcji księgowania płatności po w z i na'
      .split(' '),
};
