import 'package:vektor_core/vektor_core.dart';

/// A row of `templates` in the replica.
typedef SavedTemplate = ({String id, NotificationTemplate template});

/// Throws an [Exception] if the row cannot be read, as of a kind that this
/// version does not know.
SavedTemplate readTemplateRow(Map<String, Object?> json) =>
    switch ((json['id'], Template.fromJson(json['body']))) {
      (final String id, final NotificationTemplate template) => (
        id: id,
        template: template,
      ),
      _ => throw const FormatException('Not a template'),
    };

/// The same of a template of statements.
typedef SavedStatementTemplate = ({String id, StatementTemplate template});

/// Throws an [Exception] if the row cannot be read.
SavedStatementTemplate readStatementTemplateRow(Map<String, Object?> json) =>
    switch ((json['id'], Template.fromJson(json['body']))) {
      (final String id, final StatementTemplate template) => (
        id: id,
        template: template,
      ),
      _ => throw const FormatException('Not a template of statements'),
    };

/// A row of `notification_sources` in the replica: an app whose notifications
/// are read on a device.
typedef NotificationSource = ({
  String deviceId,
  String deviceName,
  String package,

  /// Its name on that device.
  String appLabel,
  String? templateId,
  String? accountId,
  DateTime chosenAt,

  /// Null: none since it was chosen.
  DateTime? lastNotificationAt,

  /// After so many days without a notification there is a warning.
  int silenceDays,

  /// The user has closed the warning that nothing comes from the app.
  bool warningHidden,
});

/// Throws an [Exception] if the row cannot be read.
NotificationSource readNotificationSource(Map<String, Object?> json) =>
    switch (json) {
      {
        'device_id': final String deviceId,
        'device_name': final String deviceName,
        'package': final String package,
        'app_label': final String appLabel,
        'template_id': final String? templateId,
        'account_id': final String? accountId,
        'chosen_at': final String chosenAt,
        'last_notification_at': final String? lastNotificationAt,
        'silence_days': final int silenceDays,
        'warning_hidden': final bool warningHidden,
      } =>
        (
          deviceId: deviceId,
          deviceName: deviceName,
          package: package,
          appLabel: appLabel,
          templateId: templateId,
          accountId: accountId,
          chosenAt: DateTime.parse(chosenAt),
          lastNotificationAt: lastNotificationAt == null
              ? null
              : DateTime.parse(lastNotificationAt),
          silenceDays: silenceDays,
          warningHidden: warningHidden,
        ),
      _ => throw const FormatException('Not a notification source'),
    };
