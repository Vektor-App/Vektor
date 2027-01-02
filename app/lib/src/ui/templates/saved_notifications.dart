import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../../parse/bank_text.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../entry.dart';
import '../theme.dart';

/// A notification that this device has caught. [at] is on the clocks of the
/// user.
typedef SavedText = ({String text, String package, DateTime at});

/// [now] is on the same clocks.
typedef SavedTexts = ({List<SavedText> list, DateTime now});

/// Of the app [package], or of all of them. The last one goes first, and those
/// with the same text are there once.
Future<SavedTexts> savedTexts(UserData data, {String? package}) async {
  final timeZone = await data.timeZone();
  final texts = <String>{};
  final list = [
    for (final original in await data.originals(package: package))
      if (original.text.length <= maxBankTextLength &&
          texts.add(original.text.trim()))
        (
          text: original.text.trim(),
          package: original.package,
          at: inTimeZone(original.postedAt, timeZone),
        ),
  ];

  return (list: list, now: inTimeZone(data.now(), timeZone));
}

/// The user takes one of them as a sample.
class SavedNotifications extends StatefulWidget {
  const SavedNotifications({
    required this.saved,
    required this.now,
    required this.labelOf,
    required this.onUse,
    super.key,
  });

  final List<SavedText> saved;
  final DateTime now;

  /// The name of an app. Null: they are all of one.
  final String Function(String package)? labelOf;
  final ValueChanged<SavedText> onUse;

  @override
  State<SavedNotifications> createState() => _SavedNotificationsState();
}

class _SavedNotificationsState extends State<SavedNotifications> {
  static const _page = 5;

  var _count = _page;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final SavedNotifications(:saved, :now, :labelOf, :onUse) = widget;

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
            child: Semantics(
              header: true,
              child: Text(texts.savedTitle, style: textTheme.titleMedium),
            ),
          ),
          for (final one in saved.take(_count))
            Entry(
              title: _firstWords(one.text),
              text: [
                ?labelOf?.call(one.package),
                momentText(context, one.at, now),
              ].join(', '),
              onTap: () => onUse(one),
            ),
          if (saved.length > _count)
            AtMost.of(
              TextButton(
                onPressed: () => setState(() => _count += 4 * _page),
                child: Text(texts.savedMore),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
            child: Text(
              texts.savedDays,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The whole text is seen with the sample.
  static String _firstWords(String text) {
    const length = 60;
    final line = text.replaceAll(RegExp(r'\s+'), ' ');
    if (line.length <= length) return line;

    final end = line.lastIndexOf(' ', length);

    return '${end > 0 ? line.substring(0, end) : line.characters.take(length)}…';
  }
}
