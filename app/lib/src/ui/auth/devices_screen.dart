import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/auth.dart';
import '../../local/device.dart';
import '../app_card.dart';
import '../pill.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import 'end_device_screen.dart';

class DevicesScreen extends StatelessWidget {
  const DevicesScreen({required this.session, super.key});

  final Session session;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(title: texts.devices, subtitle: texts.devicesSubtitle),
      children: [
        AppCard(
          child: StreamBuilder(
            stream: session.devices,
            builder: (context, snapshot) {
              final devices = snapshot.data ?? const [];
              if (devices.isEmpty) return Text(texts.devicesLoading);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenCards,
                children: [
                  for (final device in devices)
                    _DeviceRow(
                      device: device,
                      isThis: device.id == session.deviceId,
                      now: session.now(),
                      onEnd: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              EndDeviceScreen(session: session, device: device),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({
    required this.device,
    required this.isThis,
    required this.now,
    required this.onEnd,
  });

  final Device device;
  final bool isThis;
  final DateTime now;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    // With a long name or a large font the button goes to the next line.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.inline,
      runSpacing: AppSpace.inline,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(device.name, style: textTheme.bodyLarge),
            Text(
              isThis ? texts.devicesNow : _lastSeen(texts),
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        if (isThis)
          Pill(label: texts.devicesThis, tone: Tone.ok)
        else
          TextButton(
            onPressed: onEnd,
            style: TextButton.styleFrom(
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            child: Text(texts.devicesEnd),
          ),
      ],
    );
  }

  String _lastSeen(AppLocalizations texts) {
    final at = device.lastSeenAt.toLocal();

    return at.year == now.year
        ? texts.devicesLastSeen(at, at)
        : texts.devicesLastSeenYear(at, at);
  }
}
