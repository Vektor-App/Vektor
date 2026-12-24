import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';

/// `was → became`. The arrow is an icon: the font of the app has none.
class BecameText extends StatelessWidget {
  const BecameText({
    required this.was,
    required this.became,
    required this.style,
    super.key,
  });

  final String was;
  final String became;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: '$was '),
        const WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Icon(Icons.arrow_forward_rounded, size: 16),
        ),
        TextSpan(text: ' $became'),
      ],
    ),
    semanticsLabel: AppLocalizations.of(context)
        .transactionBecameSpoken(was, became),
    style: style,
  );
}
