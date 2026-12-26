import 'package:test/test.dart';
import 'package:vektor_app/src/parse/column_words.dart';

void main() {
  test('the headers of banks are names of columns', () {
    for (final header in [
      // Wise.
      'TransferWise ID,Date,Amount,Currency,Description,Payment Reference,'
          'Running Balance,Exchange From,Exchange To,Exchange Rate,Payer Name,'
          'Payee Name,Merchant,Total fees',
      // Revolut.
      'Type,Product,Started Date,Completed Date,Description,Amount,Fee,'
          'Currency,State,Balance',
      // Monobank.
      'Дата i час операції,Деталі операції,MCC,Сума в валюті картки (UAH),'
          'Сума в валюті операції,Валюта,Курс,Сума комісій (UAH),'
          'Сума кешбеку (UAH),Залишок після операції',
      // PrivatBank.
      'Дата,Категорія,Картка,Опис операції,Сума в валюті картки,'
          'Валюта картки,Сума в валюті транзакції,Валюта транзакції,'
          'Залишок на кінець періоду,Валюта залишку',
      // Sberbank.
      'Дата операции,Описание,Категория,Сумма в валюте счета,Остаток средств',
      'Дата,Операции по счету,Сумма в рублях,Net amount',
      'Buchungstag,Datum,Verwendungszweck,Betrag,Währung,Saldo',
    ]) {
      expect(areColumnNames(header.split(',')), isTrue, reason: header);
    }
  });

  test('a name of a person is not one of a column', () {
    for (final row in [
      'Account;Bob',
      'Account;BOB',
      'Account;Bob;Ron;Card',
      'Name;Ron',
      'Name;All',
      'Name;ALL',
      'Карта;В. И.;',
      'Card;A. I.',
      'Sum (Bob);Card',
    ]) {
      expect(areColumnNames(row.split(';')), isFalse, reason: row);
    }
  });
}
