import 'package:vektor_core/vektor_core.dart';

import '../../parse/parse_runner.dart';
import '../../parse/template_preview.dart';

/// What the [template] makes of a [text].
typedef TriedSample = ({
  String text,
  NotificationTemplate template,
  SamplePreview preview,
});

/// In the order of the [samples].
Future<List<TriedSample>> trySamples(
  ParseRunner parser,
  NotificationTemplate template,
  Future<List<String>> samples,
  Currency currency,
) async {
  final texts = await samples;
  final previews = await previewSamples(parser, template, texts, [currency]);

  return [
    for (final (index, preview) in previews.indexed)
      (text: texts[index], template: template, preview: preview),
  ];
}
