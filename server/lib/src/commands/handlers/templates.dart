import 'package:vektor_core/vektor_core.dart';

import '../../store/account_store.dart';
import '../../store/notification_source_store.dart';
import '../../store/scoped_db.dart';
import '../../store/template_store.dart';
import '../command_handler.dart';

class TemplatesHandler implements CommandHandler {
  TemplatesHandler(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

  @override
  Future<Object?> handle(ScopedDb db, Command command) => switch (command) {
    SaveTemplate() => _save(db, command),
    DeleteTemplate() => _delete(db, command),
    SaveNotificationSource() => _saveSource(db, command),
    DeleteNotificationSource() => _deleteSource(db, command),
    _ => throw ArgumentError.value(command, 'command'),
  };

  Future<Object?> _save(ScopedDb db, SaveTemplate command) async {
    final SaveTemplate(:templateId, :template) = command;
    await _checkTemplate(db, templateId);

    final id = templateId ?? _random.uuid();
    await saveTemplate(db, id, body: template.toJson());

    return {'templateId': id};
  }

  Future<Object?> _delete(ScopedDb db, DeleteTemplate command) async {
    await _checkTemplate(db, command.templateId);

    await unbindSources(db, templateId: command.templateId);
    await deleteTemplate(db, command.templateId);

    return null;
  }

  Future<Object?> _saveSource(
    ScopedDb db,
    SaveNotificationSource command,
  ) async {
    await _checkTemplate(db, command.templateId);

    if (command.accountId case final id?) {
      final account = await findAccount(db, id);

      if (account == null || !account.isActive) {
        throw const DomainError(DomainErrorCode.notFound);
      }
    }

    await saveSource(
      db,
      newId: _random.uuid(),
      device: await findDevice(db),
      package: command.package,
      appLabel: command.appLabel,
      templateId: command.templateId,
      accountId: command.accountId,
      silenceDays: command.silenceDays,
      isWarningHidden: command.warningHidden,
      at: _clock.now(),
    );

    return null;
  }

  Future<Object?> _deleteSource(
    ScopedDb db,
    DeleteNotificationSource command,
  ) async {
    if (!await deleteSource(db, await findDevice(db), command.package)) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    return null;
  }

  /// [id] is null when there is none.
  static Future<void> _checkTemplate(ScopedDb db, String? id) async {
    if (id != null && !await hasTemplate(db, id)) {
      throw const DomainError(DomainErrorCode.notFound);
    }
  }
}
