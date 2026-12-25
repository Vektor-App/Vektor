import 'package:vektor_core/vektor_core.dart';

import '../store/scoped_db.dart';
import '../store/settings_store.dart';

/// Whether an amount in the currency of [role] is for the "review" queue. While
/// the currency has no threshold, nothing is large.
Future<bool> isLarge(ScopedDb db, CurrencyRole role, int minor) async {
  final settings = await loadSettings(db);
  final threshold = switch (role) {
    CurrencyRole.primary => settings.thresholdPrimary,
    CurrencyRole.second => settings.thresholdSecond,
  };

  return threshold != null && minor.abs() >= threshold;
}
