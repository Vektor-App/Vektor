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
      feed: fields.optional('feed', FeedView.fromJson),
    ),
  );

  /// Where the page ends: `since` of the next request.
  final int rev;
  final List<Change> changes;

  /// The page can end in the middle of a command, so nothing is shown before
  /// the last one.
  final bool hasMore;

  /// Only on the last page. Null until the currency and the time zone are set.
  final FeedView? feed;

  Map<String, Object?> toJson() => {
    'rev': rev,
    'changes': [for (final change in changes) change.toJson()],
    'hasMore': hasMore,
    'feed': ?feed?.toJson(),
  };
}
