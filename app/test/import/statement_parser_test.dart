@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';

import 'statement_contract.dart';

void main() => testStatements(
  IsolateParseRunner.new,
  (name) => File('test/fixtures/statements/$name').readAsBytesSync(),
);
