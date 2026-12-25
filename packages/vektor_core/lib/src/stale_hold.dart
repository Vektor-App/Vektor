import 'limits.dart';
import 'time/local_date.dart';

/// Whether a hold is "not posted for a long time" (UC-18). [keptAt] is when the
/// user has said to keep it: then it is not marked any more.
bool isStaleHold({
  required LocalDate madeOn,
  required LocalDate today,
  required DateTime? keptAt,
}) => keptAt == null && madeOn.daysUntil(today) > staleHoldDays;
