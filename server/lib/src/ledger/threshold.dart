import 'package:vektor_core/vektor_core.dart';

import '../store/scoped_db.dart';
import '../store/settings_store.dart';

/// Whether an amount in the currency of [role] is for the "review" queue. While
/// the currency has no threshold, nothing is large.
Future<bool> isLarge(ScopedDb db, CurrencyRole role, int minor) async =>
    isAbove(await loadThreshold(db, role), minor);

Future<int?> loadThreshold(ScopedDb db, CurrencyRole role) async {
  final settings = await loadSettings(db);

  return switch (role) {
    CurrencyRole.primary => settings.thresholdPrimary,
    CurrencyRole.second => settings.thresholdSecond,
  };
}

bool isAbove(int? threshold, int minor) =>
    threshold != null && minor.abs() >= threshold;
