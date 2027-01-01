import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../command_form.dart';
import '../exchange/exchange_builder.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';

class AccountFormScreen extends StatefulWidget {
  const AccountFormScreen({
    required this.data,
    required this.currency,
    this.type = AccountType.everyday,
    this.isSecond = false,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Is chosen first.
  final AccountType type;

  /// The second currency is chosen first.
  final bool isSecond;

  @override
  State<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends State<AccountFormScreen> {
  final _balance = TextEditingController();
  final _name = TextEditingController();
  late var _type = widget.type;
  late var _isSecond = widget.isSecond;

  @override
  void dispose() {
    _balance.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.settings,
    builder: (context, settings) =>
        _buildForm(context, settings.data?.second?.currency),
  );

  /// [second] is null while its module is off.
  Widget _buildForm(BuildContext context, Currency? second) {
    final texts = AppLocalizations.of(context);
    // Another device has turned the module off since.
    final isOff = _isSecond && second == null;
    final currency = _isSecond ? second ?? widget.currency : widget.currency;
    final name = _name.text.trim();
    final balance = AmountField.parse(
      _balance.text,
      currency,
      allowsNegative: true,
    );

    return CommandForm(
      data: widget.data,
      command: name.isEmpty || balance == null
          ? null
          : (id) => CreateAccount(
              id,
              name: name,
              type: _type,
              currencyRole: _isSecond
                  ? CurrencyRole.second
                  : CurrencyRole.primary,
              balance: balance,
            ),
      missing: isOff
          ? texts.moduleOff(texts.secondCurrency)
          : balance == null
          ? texts.accountBalanceMissing
          : name.isEmpty
          ? texts.accountNameMissing
          : null,
      moduleOff: isOff ? [SecondCurrencyOff(data: widget.data)] : null,
      header: (_) => BackHeader(
        title: texts.accountNew,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: texts.accountAdd,
      runningLabel: texts.accountAdding,
      fieldErrors: {
        'balance': texts.amountRefused,
        'name': texts.accountNameRefused,
      },
      unconfirmedText: texts.accountUnconfirmed,
      unconfirmedLeave: (_) => LeaveFormScreen(
        warning: texts.accountLeaveWarning,
        text: texts.accountLeaveWarningText,
      ),
      builder: (errorOf, submit) => [
        SunBlock(
          child: AmountField(
            label: _isSecond
                ? currencyLabel(texts.accountBalance, currency)
                : texts.accountBalance,
            controller: _balance,
            currency: currency,
            isLarge: true,
            allowsNegative: true,
            error: errorOf('balance'),
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenFields,
            children: [
              LabeledField(
                label: texts.accountName,
                controller: _name,
                error: errorOf('name'),
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => submit(),
              ),
              ChipField(
                label: texts.accountType,
                chips: [
                  for (final (type, label) in [
                    (AccountType.everyday, texts.accountEveryday),
                    (AccountType.savings, texts.accountSavings),
                  ])
                    Chip(
                      label: label,
                      isSelected: type == _type,
                      onTap: () => setState(() => _type = type),
                    ),
                ],
              ),
              if (second != null)
                ChipField(
                  label: texts.accountCurrency,
                  chips: [
                    for (final (isSecond, currency) in [
                      (false, widget.currency),
                      (true, second),
                    ])
                      Chip(
                        label: isSecond
                            ? texts.accountCurrencySecond(currency.code)
                            : texts.accountCurrencyMain(currency.code),
                        isSelected: isSecond == _isSecond,
                        onTap: () => setState(() => _isSecond = isSecond),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
