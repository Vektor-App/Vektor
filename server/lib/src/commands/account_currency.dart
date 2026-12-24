import 'package:vektor_core/vektor_core.dart';

import '../store/settings_store.dart';

/// The ISO code of the currency of the accounts of [role]. Null while the user
/// has not set it.
String? accountCurrency(Settings settings, CurrencyRole role) => switch (role) {
  CurrencyRole.primary => settings.primaryCurrency,
  CurrencyRole.second when settings.hasSecondCurrency =>
    settings.secondCurrency,
  CurrencyRole.second => throw const DomainError(
    DomainErrorCode.secondCurrencyModuleOff,
  ),
};
