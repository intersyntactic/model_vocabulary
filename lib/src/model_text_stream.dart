import 'package:checked_json/checked_json.dart';
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show StreamPosition;
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart';
import 'package:is_node_vocabulary/is_node_vocabulary.dart' show EntryId;

/// A piece of a model call's text, written by the model driver while the
/// model is still answering, for the flight director to grant out to the
/// stream's destination.
///
/// Its [position] names the call by the id of the proposal that made it, so
/// [proposed] is read from there and cannot disagree with it.
final class ModelTextPiece {
  const ModelTextPiece._(this.position, this.decision, this.text);

  /// [text] at [position] of the call [decision] allowed, or null when
  /// [text] is empty.
  static ModelTextPiece? of({
    required StreamPosition position,
    required EntryId decision,
    required String text,
  }) => text.isEmpty ? null : ModelTextPiece._(position, decision, text);

  /// The kind of the logbook entry a model driver writes it as.
  static final SenderWritableKind kind = Kind.parse(
    'model-text-piece',
  )!; // a kind's letters

  final StreamPosition position;

  /// The flight director's decision that allowed the call.
  final EntryId decision;

  /// The text that arrived since the previous piece.
  final String text;

  /// The proposal that made the call.
  EntryId get proposed => position.call;

  JsonObject toJson() => .of({
    'position': position.toJson(),
    'decision': decision.hex,
    'text': text,
  });

  factory ModelTextPiece.fromJson(JsonObject j) =>
      // wire-ok: this is the wire; fromJson pairs with toJson above
      j.strictly(
        (r) =>
            ModelTextPiece.of(
              position: _positionOf(r.object('position')),
              decision: _decisionOf(r),
              text: r.string('text'),
            ) ??
            (throw JsonFieldException.at(
              j.path.named('text'),
              const WantedPhrase('some text'),
            )),
      );

  @override
  bool operator ==(Object other) =>
      other is ModelTextPiece &&
      other.position == position &&
      other.decision == decision &&
      other.text == text;

  @override
  int get hashCode => Object.hash(position, decision, text);
}

/// Every piece of a model call's text written so far is withdrawn: the
/// receiver drops what it has shown for the call. It takes the next place in
/// the call's stream, as a piece does.
final class ModelTextRetracted {
  const ModelTextRetracted({required this.position, required this.decision});

  /// The kind of the logbook entry a model driver writes it as.
  static final SenderWritableKind kind = Kind.parse(
    'model-text-retracted',
  )!; // a kind's letters

  final StreamPosition position;

  /// The flight director's decision that allowed the call.
  final EntryId decision;

  /// The proposal that made the call.
  EntryId get proposed => position.call;

  JsonObject toJson() =>
      .of({'position': position.toJson(), 'decision': decision.hex});

  factory ModelTextRetracted.fromJson(JsonObject j) =>
      // wire-ok: this is the wire; fromJson pairs with toJson above
      j.strictly(
        (r) => ModelTextRetracted(
          position: _positionOf(r.object('position')),
          decision: _decisionOf(r),
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is ModelTextRetracted &&
      other.position == position &&
      other.decision == decision;

  @override
  int get hashCode => Object.hash(position, decision);
}

StreamPosition _positionOf(JsonObject j) => j.strictly((r) {
  final call = r.parsed(
    'call',
    EntryId.parse,
    const WantedPhrase('an entry id'),
  );
  final seq = r.integer('seq');
  return StreamPosition.of(call, seq) ??
      (throw JsonFieldException.at(
        j.path.named('seq'),
        const WantedPhrase('a whole number from 0'),
      ));
});

EntryId _decisionOf(RecordingJsonReader r) =>
    r.parsed('decision', EntryId.parse, const WantedPhrase('an entry id'));
