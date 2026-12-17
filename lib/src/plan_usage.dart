import 'package:checked_json/checked_json.dart';

import 'object_of.dart';

/// Whether a plan lets calls through.
///
/// A closed set with an explicit unknown member, as `StopReason` has: a
/// status a provider ships later must not read as [allowed].
enum PlanStatus {
  allowed,

  /// Still let through, but near the limit.
  allowedWithWarning,

  rejected,

  /// A status the driver could not place. Not [allowed]: the reader decides.
  unknown;

  static PlanStatus? parse(String raw) {
    for (final s in values) {
      if (s.name == raw) return s;
    }
    return null;
  }
}

/// A provider's name for a limit narrower than the plan's general one,
/// such as one that meters only some models.
final class PlanLimitName {
  const PlanLimitName._(this.value);

  /// [raw] as a limit name, or null when it is empty or has space at
  /// either end.
  static PlanLimitName? parse(String raw) =>
      raw.isEmpty || raw.trim() != raw ? null : PlanLimitName._(raw);

  final String value;

  @override
  bool operator ==(Object other) =>
      other is PlanLimitName && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// How much of one of a plan's rolling windows is used.
///
/// A window is named by its [limit] and its [length], not by a provider's
/// name for it, so a five-hour window of the general limit reads the same
/// whichever provider reported it.
final class PlanWindow {
  PlanWindow._(this.limit, this.length, this.used, this.resetsAt, this.status);

  /// The window; an [ArgumentError] unless [length], when given, is a
  /// positive whole number of minutes and [used] is a finite amount from 0.
  factory PlanWindow.of({
    PlanLimitName? limit,
    required Duration? length,
    required double used,
    required DateTime? resetsAt,
    PlanStatus? status,
  }) => switch (_problem(length, used)) {
    null => PlanWindow._(limit, length, used, resetsAt?.toUtc(), status),
    final problem => throw ArgumentError(problem),
  };

  /// The narrower limit this window meters; null for the plan's general
  /// limit.
  final PlanLimitName? limit;

  /// How far back the window reaches, such as five hours or seven days;
  /// null when the provider did not say.
  final Duration? length;

  /// How much of it is used: 1 is all of it, and more than 1 is over.
  final double used;

  /// When it next empties; null when the provider did not say.
  final DateTime? resetsAt;

  /// Whether this window alone lets calls through; null when the provider
  /// said nothing of it.
  final PlanStatus? status;

  JsonObject toJson() => .of({
    'limit': ?limit?.value,
    'minutes': ?length?.inMinutes,
    'used': used,
    'resetsAt': ?switch (resetsAt) {
      null => null,
      final at => at.millisecondsSinceEpoch ~/ 1000,
    },
    'status': ?status?.name,
  });

  factory PlanWindow.fromJson(Object? json) {
    final j = objectOf(json, 'a plan window');
    return j.strictly((r) {
      final length = switch (r.integerOrNull('minutes')) {
        null => null,
        final minutes => Duration(minutes: minutes),
      };
      final used = r.number('used').toDouble();
      if (_problem(length, used) case final problem?) {
        throw FormatException('a plan window: $problem');
      }
      return PlanWindow._(
        r.parsedOrNull(
          'limit',
          PlanLimitName.parse,
          const WantedPhrase('a limit name'),
        ),
        length,
        used,
        switch (r.integerOrNull('resetsAt')) {
          null => null,
          final s when s.abs() <= _maxEpochSeconds =>
            DateTime.fromMillisecondsSinceEpoch(s * 1000, isUtc: true),
          _ => throw JsonFieldException.at(
            j.path.named('resetsAt'),
            const WantedPhrase('a time a DateTime holds'),
          ),
        },
        r.parsedOrNull(
          'status',
          PlanStatus.parse,
          const WantedPhrase('a plan status'),
        ),
      );
    });
  }

  /// The largest epoch time, in seconds, a [DateTime] holds.
  static const _maxEpochSeconds = 8640000000000;

  static String? _problem(Duration? length, double used) {
    if (length != null &&
        (length <= Duration.zero || length.inMicroseconds % 60000000 != 0)) {
      return 'a window is a positive whole number of minutes, not $length';
    }
    if (!(used >= 0 && used.isFinite)) return 'used is 0 or more, not $used';
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is PlanWindow &&
      other.limit == limit &&
      other.length == length &&
      other.used == used &&
      other.resetsAt == resetsAt &&
      other.status == status;

  @override
  int get hashCode => Object.hash(limit, length, used, resetsAt, status);
}

/// How much of the person's plan is used, as the provider last reported it
/// with one output.
///
/// A provider may report only when something changes, so an output without
/// one says nothing about the plan, not that it is unlimited. Which plan it
/// is follows from the account the call went out as.
final class PlanUsage {
  PlanUsage._(this.status, this.windows);

  /// The report; an [ArgumentError] if two [windows] have the same limit
  /// and length.
  factory PlanUsage.of({
    required PlanStatus? status,
    required List<PlanWindow> windows,
  }) => switch (_problem(windows)) {
    null => PlanUsage._(status, List.unmodifiable(windows)),
    final problem => throw ArgumentError(problem),
  };

  /// Whether the plan as a whole lets calls through; null when the provider
  /// said only per window, or nothing.
  final PlanStatus? status;

  /// Each window the provider reported, at most one of each limit and
  /// length.
  final List<PlanWindow> windows;

  JsonObject toJson() => .of({
    'status': ?status?.name,
    'windows': [for (final w in windows) w.toJson()],
  });

  factory PlanUsage.fromJson(Object? json) {
    return objectOf(json, 'plan usage').strictly((r) {
      final windows = [
        for (final w in r.objects('windows')) PlanWindow.fromJson(w),
      ];
      if (_problem(windows) case final problem?) {
        throw FormatException('plan usage: $problem');
      }
      return PlanUsage._(
        r.parsedOrNull(
          'status',
          PlanStatus.parse,
          const WantedPhrase('a plan status'),
        ),
        List.unmodifiable(windows),
      );
    });
  }

  static String? _problem(List<PlanWindow> windows) {
    final seen = <(PlanLimitName?, Duration?)>{};
    for (final w in windows) {
      if (!seen.add((w.limit, w.length))) {
        return 'two windows of ${w.length ?? 'unsaid length'} '
            'for ${w.limit ?? 'the general limit'}';
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is PlanUsage &&
      other.status == status &&
      other.windows.length == windows.length &&
      [for (var i = 0; i < windows.length; i++) other.windows[i] == windows[i]]
          .every((same) => same);

  @override
  int get hashCode => Object.hash(status, Object.hashAll(windows));
}
