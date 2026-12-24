import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../screen_layout.dart';
import 'time_zone_field.dart';

class TimeZoneScreen extends StatefulWidget {
  const TimeZoneScreen({required this.data, required this.timeZone, super.key});

  final UserData data;
  final String timeZone;

  @override
  State<TimeZoneScreen> createState() => _TimeZoneScreenState();
}

class _TimeZoneScreenState extends State<TimeZoneScreen> {
  late var _timeZone = widget.timeZone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return CommandForm(
      data: widget.data,
      command: (id) => UpdateSettings(id, timeZone: _timeZone),
      header: (_) =>
          BackHeader(title: texts.timeZone, subtitle: texts.timeZoneNote),
      label: texts.save,
      runningLabel: texts.saving,
      fieldErrors: {'timeZone': texts.timeZoneRefused},
      builder: (errorOf, _) => [
        AppCard(
          child: TimeZoneField(
            value: _timeZone,
            error: errorOf('timeZone'),
            onChanged: (timeZone) => setState(() => _timeZone = timeZone),
          ),
        ),
      ],
    );
  }
}
