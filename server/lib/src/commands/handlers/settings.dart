import 'package:vektor_core/vektor_core.dart';

import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../command_handler.dart';

class SettingsHandler implements CommandHandler<UpdateSettings> {
  const SettingsHandler();

  @override
  Future<Object?> handle(ScopedDb db, UpdateSettings command) async {
    // Their rules come with the accounts. Until then they are refused, not
    // dropped.
    for (final (field, value) in [
      ('primaryCurrency', command.primaryCurrency),
      ('secondCurrency', command.secondCurrency),
      ('thresholds', command.thresholds),
    ]) {
      if (value != null) throw DomainError.invalidPayload('payload.$field');
    }

    final timeZone = command.timeZone;

    if (timeZone != null && !await isTimeZone(db, timeZone)) {
      throw DomainError.invalidPayload('payload.timeZone');
    }

    await updateSettings(
      db,
      language: command.language?.name,
      timeZone: timeZone,
      modules: command.modules?.map((module) => module.name).toList(),
      setupStep: command.setupStep?.name,
    );

    return null;
  }
}
