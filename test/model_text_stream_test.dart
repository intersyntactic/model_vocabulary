import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart';
import 'package:is_model_vocabulary/is_model_vocabulary.dart';
import 'package:is_node_vocabulary/is_node_vocabulary.dart' show EntryId;
import 'package:test/test.dart';

void main() {
  final proposed = EntryId.parse('a' * 64)!;
  final decision = EntryId.parse('b' * 64)!;
  final nonce = TakeNonce.parse('c' * 32)!;
  final retractedJson = {
    'proposed': 'a' * 64,
    'decision': 'b' * 64,
    'nonce': 'c' * 32,
    'seq': 0,
  };
  final pieceJson = {...retractedJson, 'seq': 1, 'text': 'Hel'};

  ModelTextPiece? piece({int seq = 1, String text = 'Hel'}) =>
      ModelTextPiece.of(
        proposed: proposed,
        decision: decision,
        nonce: nonce,
        seq: seq,
        text: text,
      );
  ModelTextRetracted? retracted({int seq = 0}) => ModelTextRetracted.of(
    proposed: proposed,
    decision: decision,
    nonce: nonce,
    seq: seq,
  );

  Matcher refusedAt(String path) => throwsA(
    isA<JsonFieldException>().having((e) => '${e.path}', 'path', path),
  );

  test('a piece is {proposed, decision, nonce, seq, text} and reads back', () {
    expect(jsonDecode(jsonEncode(piece()!.toJson())), pieceJson);
    expect(ModelTextPiece.fromJson(JsonObject.of(pieceJson)), piece());
  });

  test('a retraction is a piece without text and reads back', () {
    expect(jsonDecode(jsonEncode(retracted()!.toJson())), retractedJson);
    expect(
      ModelTextRetracted.fromJson(JsonObject.of(retractedJson)),
      retracted(),
    );
  });

  test('a piece is never empty, but whitespace is text', () {
    expect(piece(text: ''), isNull);
    expect(
      () => ModelTextPiece.fromJson(JsonObject.of({...pieceJson, 'text': ''})),
      refusedAt('text'),
    );
    expect(ModelTextPiece.fromJson(piece(text: '\n')!.toJson()).text, '\n');
  });

  test(
    'a piece is text that can be written: no half pair, no noncharacter',
    () {
      for (final bad in ['hi \ud83d', '\ude00', 'a\uffff']) {
        expect(piece(text: bad), isNull);
      }
      final whole = piece(text: 'hi \u{1F600}')!;
      expect(ModelTextPiece.fromJson(whole.toJson()), whole);
    },
  );

  test('only a retraction is first under a nonce', () {
    expect(piece(seq: 0), isNull);
    expect(
      () => ModelTextPiece.fromJson(JsonObject.of({...pieceJson, 'seq': 0})),
      refusedAt('seq'),
    );
    expect(retracted(seq: 4)!.seq, 4);
    expect(retracted(seq: -1), isNull);
    expect(
      () => ModelTextRetracted.fromJson(
        JsonObject.of({...retractedJson, 'seq': -1}),
      ),
      refusedAt('seq'),
    );
  });

  test('names the field it refuses', () {
    for (final (key, bad) in [
      ('proposed', 'A' * 64),
      ('decision', 'b' * 63),
      ('nonce', 'c' * 64),
      ('seq', 1.5),
    ]) {
      expect(
        () => ModelTextPiece.fromJson(JsonObject.of({...pieceJson, key: bad})),
        refusedAt(key),
        reason: key,
      );
      expect(
        () => ModelTextRetracted.fromJson(
          JsonObject.of({...retractedJson, key: bad}),
        ),
        refusedAt(key),
        reason: key,
      );
    }
  });

  test('neither reads as the other, nor with a key it does not expect', () {
    expect(
      () => ModelTextRetracted.fromJson(JsonObject.of(pieceJson)),
      throwsFormatException,
    );
    expect(
      () =>
          ModelTextPiece.fromJson(JsonObject.of({...retractedJson, 'seq': 1})),
      throwsFormatException,
    );
    expect(
      () => ModelTextPiece.fromJson(
        JsonObject.of({...pieceJson, 'to': 'elsewhere'}),
      ),
      throwsFormatException,
    );
  });

  test('each is its own logbook kind', () {
    expect(ModelTextPiece.kind, Kind.parse('model-text-piece'));
    expect(ModelTextRetracted.kind, Kind.parse('model-text-retracted'));
    expect(ModelTextPiece.kind, isNot(ModelTextRetracted.kind));
  });
}
