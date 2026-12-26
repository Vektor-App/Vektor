import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../capture/notification_ingest.dart';
import '../../local/auth.dart';
import '../../local/template_row.dart';
import '../../parse/parse_runner.dart';
import '../../parse/template_draft.dart';
import '../../parse/template_preview.dart';
import '../app_scope.dart';
import '../notifications/source_screen.dart';
import 'template_screen.dart';
import 'tried_sample.dart';

/// Opens the [saved] template with its samples and with [sample], when there is
/// one. See [TemplateScreen.device].
Future<void> openTemplate(
  BuildContext context, {
  required Session session,
  required Currency currency,
  required SavedTemplate saved,
  required String? appLabel,
  VoidCallback? onReview,
  DeviceId? device,
  String? sample,
}) {
  final parser = AppScope.of(context).parser;
  final kept = session.data.samplesOf(saved.id);
  final samples = sample == null
      ? kept
      : kept.then((kept) => {...kept, sample}.toList());

  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TemplateScreen(
        data: session.data,
        currency: currency,
        id: saved.id,
        appLabel: appLabel,
        template: saved.template,
        samples: samples,
        tried: trySamples(parser, saved.template, samples, currency),
        onRerun: NotificationIngest(session, parser).rerun,
        onAccount: _chooseAccount(session, currency),
        onReview: onReview,
        device: device,
      ),
    ),
  );
}

/// A new template of the [sample], null when the screen under it has gone
/// meanwhile.
Future<Route<void>?> draftRoute(
  BuildContext context, {
  required Session session,
  required Currency currency,
  required String sample,
  required String? package,
  required String? appLabel,
  VoidCallback? onReview,
  DeviceId? device,
}) async {
  final parser = AppScope.of(context).parser;
  final template = await _draft(parser, sample, package ?? '');
  if (!context.mounted) return null;

  final samples = Future.value([sample]);
  final tried = trySamples(parser, template, samples, currency);

  return MaterialPageRoute<void>(
    builder: (_) => TemplateScreen(
      data: session.data,
      currency: currency,
      template: template,
      samples: samples,
      tried: tried,
      appLabel: appLabel,
      onRerun: NotificationIngest(session, parser).rerun,
      onAccount: _chooseAccount(session, currency),
      onReview: onReview,
      device: device,
    ),
  );
}

Future<bool> Function(BuildContext, String) _chooseAccount(
  Session session,
  Currency currency,
) => (context, package) async {
  final navigator = Navigator.of(context);
  final timeZone = await session.data.timeZone();
  if (!navigator.mounted) return false;

  final isChosen = await navigator.push(
    MaterialPageRoute<bool>(
      builder: (_) => SourceScreen(
        session: session,
        currency: currency,
        timeZone: timeZone,
        package: package,
        isRerun: false,
      ),
    ),
  );

  return isChosen ?? false;
};

Future<NotificationTemplate> _draft(
  ParseRunner parser,
  String sample,
  String package,
) async {
  try {
    final draft = await parser.run(
      DraftTask(sample, package: package),
      previewTimeout,
    );

    return draft.amount.isEmpty
        ? TemplateDraft.anyNumber(package: package)
        : draft;
  } on ParseTimeout {
    return TemplateDraft.anyNumber(package: package);
  } on ParseFailed {
    return TemplateDraft.anyNumber(package: package);
  }
}
