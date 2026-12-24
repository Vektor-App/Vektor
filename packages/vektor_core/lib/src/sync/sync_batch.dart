import '../errors/domain_error.dart';
import '../feed_view/feed_view.dart';
import '../json_reader.dart';
import 'change.dart';

/// One page of the changes of a user.
class SyncBatch {
  const SyncBatch({
    required this.rev,
    required this.changes,
    required this.hasMore,
    this.feed,
    this.feedJson,
  });

  factory SyncBatch.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace(''),
  ]) => readObject(
    json,
    at,
    (fields) => SyncBatch(
      rev: fields.required('rev', readInt),
      changes: fields.required('changes', readList(Change.fromJson)),
      hasMore: fields.required('hasMore', readBool),
      feed: fields.optional<FeedView?>('feed', _tryReadFeed),
      feedJson: fields.optional('feed', readJsonObject),
    ),
  );

  /// Where the page ends: `since` of the next request.
  final int rev;
  final List<Change> changes;

  /// The page can end in the middle of a command, so nothing is shown before
  /// the last one.
  final bool hasMore;

  /// Only on the last page. Null until the currency and the time zone are set,
  /// and when it is of a newer server and this version cannot read it.
  final FeedView? feed;

  /// The [feed] as the server has sent it, for an app update to read.
  final Map<String, Object?>? feedJson;

  Map<String, Object?> toJson() => {
    'rev': rev,
    'changes': [for (final change in changes) change.toJson()],
    'hasMore': hasMore,
    'feed': ?feedJson ?? feed?.toJson(),
  };
}

FeedView? _tryReadFeed(Object? json, JsonPlace at) {
  try {
    return FeedView.fromJson(json, at);
  } on DomainError {
    return null;
  }
}
