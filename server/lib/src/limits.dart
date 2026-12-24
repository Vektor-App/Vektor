/// Limits of design §8.
library;

const databaseAttempts = 3;
const databaseRetryDelay = Duration(seconds: 2);
const databasePingTimeout = Duration(seconds: 2);
const databaseConnections = 10;
const healthCacheTtl = Duration(seconds: 5);
const httpStopTimeout = Duration(seconds: 5);
const databaseStopTimeout = Duration(seconds: 3);
