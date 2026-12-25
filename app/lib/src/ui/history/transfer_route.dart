import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';

/// `Card → Cash`, with the [day] after it. The arrow is an icon: the font of the
/// app has none.
class TransferRoute extends StatelessWidget {
  const TransferRoute({
    required this.route,
    required this.style,
    this.day,
    super.key,
  });

  /// The names of the accounts.
  final ({String from, String to}) route;
  final TextStyle style;
  final String? day;

  @override
  Widget build(BuildContext context) {
    final (:from, :to) = route;
    final end = day == null ? '' : ', $day';

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$from '),
          const WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Icon(Icons.arrow_forward_rounded, size: 16),
          ),
          TextSpan(text: ' $to$end'),
        ],
      ),
      semanticsLabel:
          '${AppLocalizations.of(context).transferRoute(from, to)}$end',
      style: style,
    );
  }
}
