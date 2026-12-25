import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:integration_test/integration_test.dart';
import 'package:vektor_app/src/import/file_access.dart';

import '../../test/import/file_access_contract.dart';
import 'file_dialogs.dart';

/// The dialogs of the system cannot be pressed by a test: [FileDialogs] answers
/// in their place, everything else is real.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  fileAccessContract(() {
    final dialogs = FileDialogs.install();
    addTearDown(dialogs.remove);

    return (const PlatformFileAccess(), dialogs);
  });
}
