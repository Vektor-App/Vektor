/// Limits of design §8.
library;

/// The server holds a sync request without changes for this long.
const maxSyncWait = Duration(seconds: 25);

/// After an empty answer that came before the end of the wait.
const earlyAnswerPause = Duration(seconds: 2);

/// For an answer of the server, on top of the wait of a sync request.
const requestTimeout = Duration(seconds: 30);

/// The export of 5 years has about 12 MB, and the user can cancel it.
const exportTimeout = Duration(minutes: 5);
const firstRetryDelay = Duration(seconds: 2);
const maxRetryDelay = Duration(seconds: 60);
const longOfflineAfter = Duration(days: 30);
