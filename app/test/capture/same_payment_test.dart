import 'package:test/test.dart';
import 'package:vektor_app/src/capture/same_payment.dart';

void main() {
  const purchase = 'Purchase 23.60 EUR at Shop';

  for (final (name, one, other) in [
    ('the same words', purchase, purchase),
    ('another title', 'Card\n$purchase', 'Payment\n$purchase'),
    ('a title and none', 'Payment\n$purchase', purchase),
    (
      'one of several lines',
      'Payment\n$purchase',
      '2 new\nPurchase 5.00 EUR at Cafe\n$purchase',
    ),
    ('the title in the line', 'Payment\n$purchase', 'Payment: $purchase'),
    ('another title in the line', 'Card\n$purchase', 'Bank: $purchase'),
    ('a line in Russian', 'Карта\nОплата 5 EUR', 'Карта: Оплата 5 EUR'),
    ('the name of the bank', 'Карта\nОплата 5 EUR', 'Банк: Оплата 5 EUR'),
    ('only the title before it', 'Payment\n$purchase', 'Payment $purchase'),
    ('a title in every line', 'Anna\n$purchase', '2 new\nAnna  $purchase\nHi'),
    ('a dash', 'Payment\n$purchase', 'Payment — $purchase'),
    ('a hyphen', 'Payment\n$purchase', 'Bank - $purchase'),
    ('a bar', 'Payment\n$purchase', 'Bank | $purchase'),
    ('two lines', 'Card\n$purchase\nLeft 5 EUR', 'New\n$purchase\nLeft 5 EUR'),
  ]) {
    test('$name: can be one payment', () {
      expect(canBeSamePayment(one, other), isTrue);
      expect(canBeSamePayment(other, one), isTrue);
    });
  }

  for (final (name, one, other) in [
    ('the end of an amount', 'Card\n5.00 EUR', 'Card 15.00 EUR'),
    ('the end of an amount in a line', 'Card\n5.00 EUR', 'Card\n15.00 EUR'),
    ('a longer name', 'Card\n$purchase', 'Card\n${purchase}ville'),
    ('a longer name in a line', 'Card\n$purchase', 'Card: ${purchase}ville'),
    ('another amount', 'Card\nPaid 5 EUR', 'Card: Paid 6 EUR'),
    ('only the same title', 'Card\nPaid 5 EUR', 'Card\nPaid 6 EUR'),
    ('another second line', 'Card\nPaid 5 EUR\nCafe', 'Card\nPaid 5 EUR\nBar'),
    ('words before it', 'Card\n5.00 EUR', 'You have spent 5.00 EUR'),
  ]) {
    test('$name: two payments', () {
      expect(canBeSamePayment(one, other), isFalse);
      expect(canBeSamePayment(other, one), isFalse);
    });
  }
}
