import 'package:checked_json/checked_json.dart';

import 'object_of.dart';
import 'plan_usage.dart';
import 'tool_call.dart';

/// What one model call spent. [input], [cacheRead] and [output] are what
/// every driver checked so far can report; [cacheCreation] is null for a
/// driver that can't tell it apart from [input] (ChatGPT's plan has no
/// such count). [contextWindow] is the model's own limit, null when the
/// driver can't tell it (ChatGPT's plan doesn't say).
final class ModelUsage {
  const ModelUsage({
    required this.input,
    required this.cacheRead,
    required this.output,
    this.cacheCreation,
    this.contextWindow,
  });

  final int input;
  final int cacheRead;
  final int output;
  final int? cacheCreation;
  final int? contextWindow;

  /// What counts against [contextWindow]: [input] and [cacheRead] (already
  /// in context) plus whatever this call newly wrote into the cache.
  /// Never [output]: a reply's tokens leave with the reply, not the
  /// context.
  int get context => input + cacheRead + (cacheCreation ?? 0);

  JsonObject toJson() => .of({
    'input': input,
    'cacheRead': cacheRead,
    'output': output,
    'cacheCreation': cacheCreation,
    'contextWindow': contextWindow,
  });

  factory ModelUsage.fromJson(Object? json) {
    return objectOf(json, 'model usage').strictly(
      (r) => ModelUsage(
        input: r.integer('input'),
        cacheRead: r.integer('cacheRead'),
        output: r.integer('output'),
        cacheCreation: r.integerOrNull('cacheCreation'),
        contextWindow: r.integerOrNull('contextWindow'),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ModelUsage &&
      other.input == input &&
      other.cacheRead == cacheRead &&
      other.output == output &&
      other.cacheCreation == cacheCreation &&
      other.contextWindow == contextWindow;

  @override
  int get hashCode =>
      Object.hash(input, cacheRead, output, cacheCreation, contextWindow);
}

/// What one model call answered, recorded once as its outcome.
///
/// A closed set, so every reader says which it means: a cut-off reply isn't
/// the model's full word, and a proposal of tools isn't its last.
sealed class ModelReply {
  const ModelReply({required this.text, this.usage, this.planUsage});

  /// The model's text: whole if [FinishedReply], only as far as the call
  /// got if [CutOffReply], what it said before its calls if
  /// [ProposedToolCalls].
  final String text;

  /// What the call spent, when the driver can report it. Null for a
  /// driver that can't, and for every reply recorded before usage existed.
  final ModelUsage? usage;

  /// The latest plan state the provider reported with this reply; null
  /// when it reported none, which a provider that reports only on a change
  /// often does.
  final PlanUsage? planUsage;

  /// The reply's JSON. A finished reply with neither usage is a bare
  /// string, as every reply was before usage existed. `planUsage` is left
  /// out when null, so a reply without one encodes as it did before; a
  /// reader older than it refuses a reply that carries one.
  ///
  /// A [ProposedToolCalls] nests under `proposedToolCalls`, with no `text`
  /// beside it: a reader built before it existed reads any object with a
  /// `text` as a finished reply, so it has to fail on this one instead.
  Object? toJson() => switch (this) {
    FinishedReply(:final text, usage: null, planUsage: null) => text,
    FinishedReply(:final text, :final usage, :final planUsage) ||
    CutOffReply(:final text, :final usage, :final planUsage) => {
      'text': text,
      'usage': ?usage?.toJson(),
      'planUsage': ?planUsage?.toJson(),
      if (this is CutOffReply) 'incomplete': true,
    },
    ProposedToolCalls(
      :final text,
      :final calls,
      :final continuation,
      :final usage,
      :final planUsage,
    ) =>
      {
        'proposedToolCalls': {
          'text': text,
          'calls': [for (final c in calls) c.toJson()],
          'continuation': ?continuation?.text,
          'usage': ?usage?.toJson(),
          'planUsage': ?planUsage?.toJson(),
        },
      },
  };

  static ModelReply fromJson(Object? json) {
    final bare = switch (json) {
      final String s => s,
      JsonString(:final value) => value,
      _ => null,
    };
    if (bare != null) return FinishedReply(text: bare);
    final outer = objectOf(json, 'a model reply');
    if (outer.has('proposedToolCalls')) {
      return outer.strictly((o) {
        final j = objectOf(o.value('proposedToolCalls'), 'proposed tool calls');
        return j.strictly(
          (r) => ProposedToolCalls(
            text: r.string('text'),
            calls: callsFromJson(r, j.path),
            continuation: continuationFromJson(r),
            usage: _usage(r),
            planUsage: _planUsage(r),
          ),
        );
      });
    }
    return outer.strictly((r) {
      final text = r.string('text');
      final usage = _usage(r);
      final planUsage = _planUsage(r);
      return r.booleanOrNull('incomplete') ?? false
          ? CutOffReply(text: text, usage: usage, planUsage: planUsage)
          : FinishedReply(text: text, usage: usage, planUsage: planUsage);
    });
  }

  static ModelUsage? _usage(RecordingJsonReader r) {
    final usage = r.valueOrNull('usage');
    return usage == null ? null : ModelUsage.fromJson(usage);
  }

  static PlanUsage? _planUsage(RecordingJsonReader r) {
    final planUsage = r.valueOrNull('planUsage');
    return planUsage == null ? null : PlanUsage.fromJson(planUsage);
  }
}

/// The model was done: [text] is its whole reply.
final class FinishedReply extends ModelReply {
  const FinishedReply({required super.text, super.usage, super.planUsage});
}

/// The call ran and spent tokens, but [text] ends before the model was
/// done.
final class CutOffReply extends ModelReply {
  const CutOffReply({required super.text, super.usage, super.planUsage});
}

/// The model stopped to have [calls] run, never none, and waits for their
/// results; nothing has run. [text] is what it said first, possibly empty.
final class ProposedToolCalls extends ModelReply {
  ProposedToolCalls({
    required super.text,
    required List<ToolCall> calls,
    this.continuation,
    super.usage,
    super.planUsage,
  }) : calls = nonEmptyCalls(calls);

  final List<ToolCall> calls;
  final ProviderContinuation? continuation;
}
