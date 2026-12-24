import 'package:vektor_core/vektor_core.dart';

import '../store/scoped_db.dart';

/// Carries out the commands of one group of design §4.3.
abstract interface class CommandHandler<C extends Command> {
  /// Returns the `result` of the answer, a JSON value.
  Future<Object?> handle(ScopedDb db, C command);
}
