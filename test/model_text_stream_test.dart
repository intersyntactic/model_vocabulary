import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show StreamPosition;
import 'package:is_model_vocabulary/is_model_vocabulary.dart';
import 'package:is_node_vocabulary/is_node_vocabulary.dart' show EntryId;
import 'package:test/test.dart';

void main() {
  final callHex = 'a' * 64;
  final decisionHex = 'b' * 64;
  final call = EntryId.parse(callHex)!;
  final decision = EntryId.parse(decisionHex)!;
  StreamPosition at(int seq) => StreamPosition.of(call, seq)!;

  Matcher refusedAt(String path) => throwsA(
    isA<JsonFieldException>().having((e) => '${e.path}', 'path', path),
  );

  group('ModelTextPiece', () {
    final piece = ModelTextPiece.of(
      position: at(3),
      decision: decision,
      text: 'Hel',
    )!;
    final json = {
      'position': {'call': callHex, 'seq': 3},
      'decision': decisionHex,
      'text': 'Hel',
    };

    test('is {position, decision, text} and reads back', () {
      expect(jsonDecode(jsonEncode(piece.toJson())), json);
      final back = ModelTextPiece.fromJson(JsonObject.of(json));
      expect(back, piece);
      expect(back.proposed, call);
    });

    test('is never empty', () {
      expect(
        ModelTextPiece.of(position: at(0), decision: decision, text: ''),
        isNull,
      );
      expect(
        () => ModelTextPiece.fromJson(JsonObject.of({...json, 'text': ''})),
        refusedAt('text'),
      );
    });

    test('keeps whitespace, which is text', () {
      final newline = ModelTextPiece.of(
        position: at(0),
        decision: decision,
        text: '\n',
      )!;
      expect(ModelTextPiece.fromJson(newline.toJson()).text, '\n');
    });

    test('refuses a bad id or place, naming it', () {
      for (final (bad, path) in [
        ({...json, 'decision': 'B' * 64}, 'decision'),
        (
          {
            ...json,
            'position': {'call': 'x', 'seq': 0},
          },
          'position.call',
        ),
        (
          {
            ...json,
            'position': {'call': callHex, 'seq': -1},
          },
          'position.seq',
        ),
        (
          {
            ...json,
            'position': {'call': callHex, 'seq': 1.5},
          },
          'position.seq',
        ),
      ]) {
        expect(
          () => ModelTextPiece.fromJson(JsonObject.of(bad)),
          refusedAt(path),
          reason: '$bad',
        );
      }
    });

    test('refuses a key it does not expect, at either level', () {
      for (final bad in [
        {...json, 'proposed': callHex},
        {
          ...json,
          'position': {'call': callHex, 'seq': 3, 'to': 'elsewhere'},
        },
      ]) {
        expect(
          () => ModelTextPiece.fromJson(JsonObject.of(bad)),
          throwsFormatException,
          reason: '$bad',
        );
      }
    });
  });

  group('ModelTextRetracted', () {
    final json = {
      'position': {'call': callHex, 'seq': 4},
      'decision': decisionHex,
    };

    test('is {position, decision} and reads back', () {
      final retracted = ModelTextRetracted(position: at(4), decision: decision);
      expect(jsonDecode(jsonEncode(retracted.toJson())), json);
      final back = ModelTextRetracted.fromJson(JsonObject.of(json));
      expect(back, retracted);
      expect(back.proposed, call);
    });

    test('refuses text, so a piece never reads as a retraction', () {
      expect(
        () => ModelTextRetracted.fromJson(
          JsonObject.of({...json, 'text': 'Hel'}),
        ),
        throwsFormatException,
      );
    });
  });

  test('each is its own logbook kind', () {
    expect('${ModelTextPiece.kind}', contains('model-text-piece'));
    expect('${ModelTextRetracted.kind}', contains('model-text-retracted'));
  });
}
