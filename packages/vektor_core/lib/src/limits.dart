/// Names, merchants and "what for".
const maxNameLength = 200;
const maxReasonLength = 1000;
const maxStatementLineLength = 1000;
const maxTemplateBytes = 20 * 1024;
const maxKnownWords = 50;
const maxSilenceDays = 365;

/// After more days than this a hold without a posting is marked.
const staleHoldDays = 14;

/// The largest amount in minor units, by absolute value.
const maxAmountMinor = 1000000000000000;
const maxImportLines = 10000;
const maxSplits = 20;
const maxScenarioChanges = 20;

/// `N` in "once every N periods".
const maxFrequencyPeriods = 120;

/// The last year in which a plan can start: the payouts and payments after it
/// still have to be dates, up to the year 9999.
const maxPlanYear = 9998;

/// A balance older than this gets the mark "by the balance as of".
const oldBalanceAfter = Duration(days: 3);
const maxStatementColumns = 100;
