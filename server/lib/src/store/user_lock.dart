import '../ids.dart';
import 'db.dart';

/// Makes the changes of one user run one at a time (D-5). Held until the end of
/// the transaction.
Future<void> lockUser(Tx tx, UserId id) => tx.execute(
  r'SELECT pg_advisory_xact_lock(hashtextextended($1::text, 0))',
  parameters: [id.value],
);
