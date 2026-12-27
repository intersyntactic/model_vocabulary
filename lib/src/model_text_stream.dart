import 'package:checked_json/checked_json.dart';
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart';
import 'package:is_node_vocabulary/is_node_vocabulary.dart' show EntryId;

/// What a model driver writes to the logbook while a model call is still
/// answering: a piece of its text ([ModelTextPiece]), or the withdrawal of
/// all of it so far ([ModelTextRetracted]).
///
/// Every field is the driver's own claim, for the flight director to check
/// before anything goes out.
sealed class ModelTextStreamEntry {
  const ModelTextStreamEntry._({
    required this.proposed,
    required this.decision,
    required this.nonce,
    required this.seq,
  });

  /// The proposal that made the call.
  final EntryId proposed;

  /// The flight director's decision that allowed the call.
  final EntryId decision;

  /// Which driver process wrote this, so a rerun's entries are told apart
  /// from those of the run before it.
  final TakeNonce nonce;

  /// This entry's place among those written for [decision] under [nonce],
  /// from 0. A driver process has one nonce for every call it serves, so it
  /// counts each call's entries apart. Not the place the destination is
  /// given: the flight director counts what it grants itself.
  final int seq;

  JsonObject toJson() => .of({
    'proposed': proposed.hex,
    'decision': decision.hex,
    'nonce': nonce.hex,
    'seq': seq,
    ...switch (this) {
      ModelTextPiece(:final text) => {'text': text},
      ModelTextRetracted() => const <String, Object?>{},
    },
  });
}

/// The text that arrived since the entry before it.
///
/// Its [seq] is never 0: a run's first entry for a call is a
/// [ModelTextRetracted], which clears whatever an earlier run left.
final class ModelTextPiece extends ModelTextStreamEntry {
  const ModelTextPiece._({
    required super.proposed,
    required super.decision,
    required super.nonce,
    required super.seq,
    required this.text,
  }) : super._();

  /// Null when [seq] is below 1, or when [text] is empty or is not
  /// [isInterchangeText]. A model's text can arrive with a surrogate pair
  /// split between two chunks, so a driver holds back the first half until
  /// the second arrives, and passes what still can't be written through
  /// [replaceNonInterchangeCharacters].
  static ModelTextPiece? of({
    required EntryId proposed,
    required EntryId decision,
    required TakeNonce nonce,
    required int seq,
    required String text,
  }) => text.isEmpty || !isInterchangeText(text) || seq < 1
      ? null
      : ModelTextPiece._(
          proposed: proposed,
          decision: decision,
          nonce: nonce,
          seq: seq,
          text: text,
        );

  /// The kind of the logbook entry it is written as.
  static final SenderWritableKind kind = Kind.parse(
    'model-text-piece',
  )!; // a kind's letters

  final String text;

  factory ModelTextPiece.fromJson(JsonObject j) => j.strictly(
    (r) => ModelTextPiece._(
      proposed: _proposed(r),
      decision: _decision(r),
      nonce: _nonce(r),
      seq: _seqFrom(1, r, j.path),
      text: switch (r.string('text')) {
        '' => throw JsonFieldException.at(
          j.path.named('text'),
          const WantedPhrase('some text'),
        ),
        final text => text,
      },
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is ModelTextPiece &&
      other.proposed == proposed &&
      other.decision == decision &&
      other.nonce == nonce &&
      other.seq == seq &&
      other.text == text;

  @override
  int get hashCode => Object.hash(proposed, decision, nonce, seq, text);
}

/// All of the call's text so far is withdrawn, whichever run wrote it. Every
/// run of a call starts with one, at [seq] 0.
final class ModelTextRetracted extends ModelTextStreamEntry {
  const ModelTextRetracted._({
    required super.proposed,
    required super.decision,
    required super.nonce,
    required super.seq,
  }) : super._();

  /// Null when [seq] is negative.
  static ModelTextRetracted? of({
    required EntryId proposed,
    required EntryId decision,
    required TakeNonce nonce,
    required int seq,
  }) => seq < 0
      ? null
      : ModelTextRetracted._(
          proposed: proposed,
          decision: decision,
          nonce: nonce,
          seq: seq,
        );

  /// The kind of the logbook entry it is written as.
  static final SenderWritableKind kind = Kind.parse(
    'model-text-retracted',
  )!; // a kind's letters

  factory ModelTextRetracted.fromJson(JsonObject j) => j.strictly(
    (r) => ModelTextRetracted._(
      proposed: _proposed(r),
      decision: _decision(r),
      nonce: _nonce(r),
      seq: _seqFrom(0, r, j.path),
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is ModelTextRetracted &&
      other.proposed == proposed &&
      other.decision == decision &&
      other.nonce == nonce &&
      other.seq == seq;

  @override
  int get hashCode => Object.hash(proposed, decision, nonce, seq);
}

EntryId _proposed(RecordingJsonReader r) =>
    r.parsed('proposed', EntryId.parse, const WantedPhrase('an entry id'));

EntryId _decision(RecordingJsonReader r) =>
    r.parsed('decision', EntryId.parse, const WantedPhrase('an entry id'));

TakeNonce _nonce(RecordingJsonReader r) =>
    r.parsed('nonce', TakeNonce.parse, const WantedPhrase('a take nonce'));

int _seqFrom(int first, RecordingJsonReader r, FieldPath path) {
  final seq = r.integer('seq');
  if (seq >= first) return seq;
  throw JsonFieldException.at(
    path.named('seq'),
    first == 0
        ? const WantedPhrase('a whole number from 0')
        : const WantedPhrase('a whole number from 1'),
  );
}
