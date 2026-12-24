import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';

/// The same command for the same [n].
Command testCommand(int n) => UpdateSettings(
  CommandId.random(SeededRandomSource(n)),
  timeZone: 'Zone/$n',
);
