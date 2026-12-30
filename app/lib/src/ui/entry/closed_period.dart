import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Whether [day] is before the open period of the [feed].
bool isInClosedPeriod(FeedView? feed, LocalDate day) {
  final period = feed?.current;
  final start = period?.start;

  return period?.kind == PeriodKind.regular &&
      start != null &&
      day.compareTo(start) < 0;
}

/// What a transaction in a closed period changes.
class ClosedPeriodNote extends StatelessWidget {
  const ClosedPeriodNote({this.correctsReserve = false, super.key});

  /// What the period has covered of it changes.
  final bool correctsReserve;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return WarningBlock(
      tone: Tone.warn,
      title: texts.entryClosed,
      text: correctsReserve ? texts.entryClosedReserve : texts.entryClosedText,
    );
  }
}
