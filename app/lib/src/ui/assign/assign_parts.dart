import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../day_text.dart';
import '../history/transaction_text.dart';
import '../money_text.dart';
import '../review/review_card.dart' show signedText;
import '../savings/savings_text.dart';
import '../savings/savings_used.dart';
import '../sun_block.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'assign_subject.dart';

/// The name that the question shows for its transaction.
String subjectName(AppLocalizations texts, AssignSubject subject) =>
    transactionName(
      texts,
      subject.transaction,
      otherAccount: otherAccountName(
        subject.transaction,
        subject.all,
        subject.shown.allAccounts,
      ),
      purpose: subject.purpose,
    );

/// The transaction that is asked about.
class SubjectBlock extends StatelessWidget {
  const SubjectBlock({
    required this.subject,
    this.namesOther = true,
    this.showsCode = false,
    super.key,
  });

  final AssignSubject subject;

  /// False: the account of the other side is hidden now.
  final bool namesOther;

  /// Also of the primary currency: next to an amount in the other one.
  final bool showsCode;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final texts = AppLocalizations.of(context);
        final textTheme = Theme.of(context).textTheme;
        final AssignSubject(:transaction, :currency, :shown, :timeZone) =
            subject;
        final name = accountName(
          texts,
          shown.allAccounts,
          transaction.accountId,
        );
        final account =
            showsCode ||
                subject.hasSecond && !(subject.account?.isPrimary ?? true)
            ? currencyLabel(name, currency)
            : name;
        final moment = transactionMomentText(
          context,
          transaction,
          shown.now,
          timeZone,
        );

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                namesOther
                    ? subjectName(texts, subject)
                    : transactionName(
                        texts,
                        transaction,
                        purpose: subject.purpose,
                      ),
                style: textTheme.titleMedium,
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  signedText(context, Money(transaction.minor, currency)),
                  style: textTheme.displayMedium,
                ),
              ),
              Text('$account, $moment'),
            ],
          ),
        );
      },
    ),
  );
}

/// Why what the user has chosen was not taken. Null: another try can help.
Widget? assignRefusal(
  AppLocalizations texts,
  DomainError error,
  AssignSubject subject,
) => switch (error.code) {
  DomainErrorCode.savingsUsed => SavingsUsedBlock(
    data: subject.data,
    ids: error.params['list'],
    savings: subject.savings,
  ),
  DomainErrorCode.closedPeriodsNotRewritten => _Refusal(
    title: texts.assignClosed,
    text: texts.assignClosedText,
  ),
  DomainErrorCode.notFound || DomainErrorCode.invalidPayload => _Refusal(
    title: texts.assignRefused,
    text: texts.assignRefusedText,
  ),
  _ => null,
};

class _Refusal extends StatelessWidget {
  const _Refusal({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: WarningBlock(tone: Tone.bad, title: title, text: text),
  );
}

/// `150.00, Mar 9`.
String amountAndDay(
  BuildContext context,
  AssignSubject subject,
  Money amount,
  LocalDate day,
) =>
    '${moneyText(context, amount)}, '
    '${dayText(context, day, today: dayOf(subject.shown.now))}';
