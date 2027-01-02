/// Limits of design §8.
library;

const databaseAttempts = 3;
const databaseRetryDelay = Duration(seconds: 2);
const databasePingTimeout = Duration(seconds: 2);
const databaseConnections = 10;
const healthCacheTtl = Duration(seconds: 5);
const httpStopTimeout = Duration(seconds: 5);
const databaseStopTimeout = Duration(seconds: 3);
const maxConcurrentHashes = 2;
const hashSlotWait = Duration(seconds: 2);
const maxFailedSignIns = 5;
const signInLockTtl = Duration(minutes: 15);
const purgeInterval = Duration(hours: 24);
const authEventTtl = Duration(days: 90);
const failedSignInTtl = Duration(days: 90);
const endedLockTtl = Duration(days: 1);
const temporaryPasswordTtl = Duration(hours: 72);
const sessionIdleTtl = Duration(days: 90);
const lastSeenInterval = Duration(minutes: 10);
const endedSessionTtl = Duration(days: 180);
const minPasswordLength = 10;
const maxPasswordLength = 1000;
const maxBodyBytes = 1024 * 1024;
const maxImportBodyBytes = 16 * 1024 * 1024;
const maxDiscardedBytes = 16 * 1024 * 1024;
const discardTimeout = Duration(seconds: 5);
const maxSyncChanges = 1000;
const feedCacheSize = 64;
const forecastPayouts = 12;

/// Of a user: each that is on is one more forecast in the feed.
const maxScenarios = 20;

/// Previews and imports of statements at once, one for each user.
const maxConcurrentImports = 2;

/// How long one waits for its place. The client gives a request 30 seconds.
const importSlotWait = Duration(seconds: 10);

/// Exports at once: each holds all data of a user in the memory.
const maxConcurrentExports = 1;
const exportSlotWait = Duration(seconds: 10);

/// How long a user has no other export while one is being sent. The client gives
/// an export as much.
const exportSendLimit = Duration(minutes: 5);

/// How many commands of a user wait for the one that runs.
const maxWaitingCommands = 20;

/// How many lines of a statement are inserted at once.
const importChunk = 500;

/// How long an import works before the other requests have their turn.
const importSlice = Duration(milliseconds: 10);

/// How many closed periods a hint is the average of, at most.
const hintPeriods = 6;

/// How far the dates of one transfer, purchase or payment may be apart.
const matchingDays = 3;

/// How long before the payday an inflow can still be taken for the payout.
const earlyPayoutDays = 7;

/// In percent of the posting: the bank converts a purchase at its own rate.
const maxFxDifference = 10;

/// In percent of the planned payment.
const maxPaymentDifference = 5;

const maxSyncWait = Duration(seconds: 25);

/// How far the clock of a phone may be ahead of the server.
const maxClockSkew = Duration(minutes: 5);
