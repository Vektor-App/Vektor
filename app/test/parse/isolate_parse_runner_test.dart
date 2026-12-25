@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';

import 'runner_contract.dart';

void main() => testRunner(IsolateParseRunner.new);
