import 'package:vektor_core/vektor_core.dart';

import '../local/auth.dart';
import '../local/original_notification.dart';
import '../local/template_row.dart';
import '../local/time_zone.dart';
import '../parse/one_time_code.dart';
import '../parse/parse_runner.dart';
import '../parse/read_notification.dart';
import 'notification_channel.dart';
import 'same_payment.dart';

/// Android puts the summary of a group next to its notifications: it and one of
/// them with the same words, posted within this time, can be one payment.
const _sameEvent = Duration(seconds: 5);

/// What a re-run has done with the saved notifications of an app.
class RerunReport {
  const RerunReport({
    this.recorded = 0,
    this.waiting = 0,
    this.leftReview = 0,
    this.known = 0,
    this.unrecognized = 0,
    this.dismissed = 0,
  });

  /// New transactions.
  final int recorded;

  /// Those of them that the server does not have yet.
  final int waiting;

  /// Of the "review" queue.
  final int leftReview;

  /// Were recorded before.
  final int known;
  final int unrecognized;

  /// The user has dismissed them before.
  final int dismissed;
}

/// Why nothing can be run again.
enum RerunRefusal {
  /// No notification of the app is on this device.
  nothingSaved,

  /// The app is not read on this device any more.
  notChosen,
  noAccount,
}

/// Makes records of the caught notifications (UC-12). Their texts stay here.
class NotificationIngest {
  NotificationIngest(
    this._session,
    this._parser, {
    this._channel,
    this._mayTake = _always,
  });

  final Session _session;
  final ParseRunner _parser;

  /// Null where nothing is caught.
  final NotificationChannel? _channel;

  /// False: the next notification waits in the inbox.
  final bool Function() _mayTake;

  static bool _always() => true;

  /// Takes everything that is waiting. A notification is asked for once: one
  /// that cannot be read goes to the "review" queue like any other unrecognized
  /// one. An error comes only from the database. Then nothing can be saved, and
  /// the rest waits for the next call.
  Future<void> drainOnce() async {
    await _session.data.purgeOriginals();

    await for (final raw in _channel!.drain()) {
      if (!_mayTake() || !await _take(raw)) return;
    }
  }

  /// False: it is not known yet what to do with it.
  Future<bool> _take(RawNotification raw) async {
    final RawNotification(:package, :key, :text, :postedAt, :isSummary) = raw;
    final Session(:data, :db, :engine) = _session;
    final source = await _sourceOf(package);

    // Without a row the user has removed the app.
    if (source == null) return data.isLoaded;
    if (await db.hasOriginal(
      package: package,
      key: key,
      text: text,
      postedAt: postedAt,
    )) {
      return true;
    }

    final original = OriginalNotification(
      sourceRef: data.newCommandId().value,
      package: package,
      key: key,
      text: text,
      postedAt: postedAt,
      isRecognized: false,
      isSummary: isSummary,
    );
    final result = await _read(
      original,
      await _templateOf(source),
      await _currencyOf(source),
    );
    if (result is Skipped) {
      await _countDropped(original);

      return true;
    }

    final parsed = result is Recognized && !await _isRepeated(original)
        ? result.parsed
        : null;
    final command = _commandOf(original, parsed);
    await db.saveOriginal(
      parsed == null ? original : original.recognized(),
      command,
    );
    // It is in the outbox already: this one sends it.
    await engine.record(command);

    return true;
  }

  /// Reads the saved notifications of the app of the [template] once more, those
  /// without a transaction. Throws [RerunRefused] when that cannot be done.
  Future<RerunReport> rerun(NotificationTemplate template) async {
    final Session(:data, :db, :engine) = _session;
    final originals = await data.originals(package: template.package);
    if (originals.isEmpty) {
      throw const RerunRefused(RerunRefusal.nothingSaved);
    }

    final source = await _sourceOf(template.package);
    if (source == null) throw const RerunRefused(RerunRefusal.notChosen);
    if (source.accountId == null) {
      throw const RerunRefused(RerunRefusal.noAccount);
    }

    final currency = await _currencyOf(source);
    final before = await data.recordedOf(originals);
    final sent = <String>{};
    var known = 0;
    var dismissed = 0;
    var unrecognized = 0;

    // The oldest one first, as they came.
    for (final original in originals.reversed) {
      final ref = original.sourceRef;
      if (before.transactions.contains(ref) || before.unsent.contains(ref)) {
        known++;
        continue;
      }
      if (before.dismissed.contains(ref)) {
        dismissed++;
        continue;
      }

      final result = await _read(original, template, currency);
      if (result is Skipped) {
        await db.deleteOriginal(ref);
        await _countDropped(original);
      }

      if (result is Recognized && !await _isRepeated(original)) {
        await engine.record(_commandOf(original, result.parsed));
        await db.markRecognized(ref);
        sent.add(ref);
      } else {
        unrecognized++;
      }
    }

    await data.sent();
    final after = await data.recordedOf(originals);
    final waiting = sent.where(after.unsent.contains).length;
    final recorded = sent.where(after.transactions.contains).length;

    return RerunReport(
      recorded: recorded + waiting,
      waiting: waiting,
      leftReview: before.waiting.difference(after.waiting).length,
      known: known,
      unrecognized: unrecognized + sent.length - recorded - waiting,
      dismissed: dismissed,
    );
  }

  /// Whatever goes wrong with one text must not stop those after it.
  Future<NotificationResult> _read(
    OriginalNotification original,
    NotificationTemplate? template,
    Currency? currency,
  ) async {
    // Also when the template is too slow, or there is none.
    if (hasOneTimeCode(original.text)) return const Skipped();
    if (template == null || currency == null) return const Unrecognized();

    try {
      return await readNotification(
        _parser,
        template,
        original.text,
        currency,
        postedOn: await _dayOf(original),
      );
    } on Object {
      return const Unrecognized();
    }
  }

  /// Not its text: the user can see how many were not kept.
  Future<void> _countDropped(OriginalNotification original) async =>
      _session.db.saveDropped(original, await _dayOf(original));

  Future<LocalDate> _dayOf(OriginalNotification original) async =>
      dayOf(inTimeZone(_momentOf(original), await _session.data.timeZone()));

  /// Whether the payment is recorded from the summary of the group, or from the
  /// notification of this summary. It can also be a second payment like it, so
  /// the user decides. One summary stands for one notification: the next one
  /// with the same words is another payment.
  Future<bool> _isRepeated(OriginalNotification original) async {
    final moment = _momentOf(original);
    final near = await _session.db
        .watchOriginals(
          from: moment.subtract(_sameEvent),
          until: moment.add(_sameEvent),
          package: original.package,
        )
        .first;

    final same = near.where(
      (other) =>
          other.key != original.key &&
          canBeSamePayment(other.text, original.text),
    );
    final recorded = same.where(
      (other) => other.isRecognized && _canBePair(other, original),
    );
    final waiting = same.where(
      (other) => !other.isRecognized && !_canBePair(other, original),
    );

    return recorded.length > waiting.length;
  }

  /// A summary and a notification. One that was caught before the app wrote down
  /// which it is can be both.
  static bool _canBePair(OriginalNotification a, OriginalNotification b) =>
      a.isSummary == null || b.isSummary == null || a.isSummary != b.isSummary;

  RecordNotification _commandOf(
    OriginalNotification original,
    ParsedNotification? parsed,
  ) => RecordNotification(
    _session.data.newCommandId(),
    sourceRef: original.sourceRef,
    notificationKey: OriginalNotification.hashOf(original.key),
    package: original.package,
    postedAt: _momentOf(original),
    parsed: parsed,
  );

  /// A bank can put any time into a notification, and a clock can be wrong.
  DateTime _momentOf(OriginalNotification original) {
    final now = _session.data.now();

    return original.postedAt.isAfter(now) ? now : original.postedAt;
  }

  Future<NotificationSource?> _sourceOf(String package) async =>
      (await _session.data.notificationSources.first)
          .where(
            (source) =>
                source.package == package &&
                source.deviceId == _session.deviceId.value,
          )
          .firstOrNull;

  /// Of the account of the [source]. Without one nothing is recorded, but a text
  /// that the template skips is still not saved.
  Future<Currency?> _currencyOf(NotificationSource source) async {
    final data = _session.data;
    final settings = await data.settings.first;
    final account = (await data.everyAccount.first)
        .where((account) => account.id == source.accountId)
        .firstOrNull;

    return account?.isPrimary ?? true
        ? settings?.primaryCurrency
        : settings?.secondCurrency;
  }

  Future<NotificationTemplate?> _templateOf(NotificationSource source) async =>
      (await _session.data.templates.first)
          .where((saved) => saved.id == source.templateId)
          .firstOrNull
          ?.template;
}

class RerunRefused implements Exception {
  const RerunRefused(this.reason);

  final RerunRefusal reason;
}
