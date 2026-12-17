import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_model_vocabulary/is_model_vocabulary.dart';
import 'package:test/test.dart';

void main() {
  final account = ModelAccountName.parse('anthropic-api')!;
  final model = ModelName.parse('claude-opus-5-5')!;

  group('ModelAccountName', () {
    test('takes lowercase letters, digits, - and _', () {
      expect(ModelAccountName.parse('anthropic-api')?.name, 'anthropic-api');
      expect(ModelAccountName.parse('seat_2'), isNotNull);
    });

    test('refuses anything else', () {
      for (final raw in ['', 'Not Valid', '-leading', 'a.b', 'ANTHROPIC']) {
        expect(ModelAccountName.parse(raw), isNull, reason: raw);
      }
    });
  });

  group('ModelName', () {
    test('takes any id without whitespace', () {
      expect(ModelName.parse('claude-opus-5-5')?.value, 'claude-opus-5-5');
      expect(ModelName.parse('gpt-5.1'), isNotNull);
    });

    test('refuses blank or whitespace', () {
      for (final raw in ['', 'claude opus', ' x', 'x\n']) {
        expect(ModelName.parse(raw), isNull, reason: raw);
      }
    });
  });

  group('ModelAndAccount', () {
    final pair = ModelAndAccount(account: account, model: model);

    test('is {account, model}', () {
      expect(jsonDecode(jsonEncode(pair.toJson())), {
        'account': 'anthropic-api',
        'model': 'claude-opus-5-5',
      });
    });

    test('reads back', () {
      expect(
        ModelAndAccount.fromJson(jsonDecode(jsonEncode(pair.toJson()))),
        pair,
      );
    });

    test('refuses a bad name, a missing field or a key it does not expect', () {
      for (final bad in <Object?>[
        {'account': 'Not Valid', 'model': 'claude-opus-5-5'},
        {'account': 'anthropic-api', 'model': ''},
        {'account': 'anthropic-api'},
        {'account': 'anthropic-api', 'model': 'm', 'seat': 'x'},
        'not an object',
      ]) {
        expect(
          () => ModelAndAccount.fromJson(bad),
          throwsFormatException,
          reason: '$bad',
        );
      }
    });
  });

  group('ModelTextArriving', () {
    test('keeps the JSON it had as a kind of Progress', () {
      expect(jsonDecode(jsonEncode(const ModelTextArriving('Hel').toJson())), {
        'kind': 'modelTextArriving',
        'text': 'Hel',
      });
      expect(
        ModelTextArriving.fromJson({'kind': 'modelTextArriving', 'text': 'lo'})
            .text,
        'lo',
      );
    });

    test('refuses another kind, or a key it does not expect', () {
      for (final bad in <Object?>[
        {'kind': 'printed', 'text': 'a line'},
        {'kind': 'modelTextArriving', 'text': 'a', 'seq': 1},
        {'kind': 'modelTextArriving'},
        'not an object',
      ]) {
        expect(
          () => ModelTextArriving.fromJson(bad),
          throwsFormatException,
          reason: '$bad',
        );
      }
    });
  });

  group('ModelCall', () {
    const request = '{"tools":[],"items":[{"kind":"user","text":"hello"}]}';
    final call = ModelCall(
      account: account,
      model: model,
      systemPrompt: 'be terse',
      request: request,
    );

    test('is {account, model, systemPrompt, request}', () {
      expect(jsonDecode(jsonEncode(call.toJson())), {
        'account': 'anthropic-api',
        'model': 'claude-opus-5-5',
        'systemPrompt': 'be terse',
        'request': request,
      });
    });

    test('reads back with the request byte for byte', () {
      final back = ModelCall.fromJson(jsonDecode(jsonEncode(call.toJson())));
      expect(back.account, account);
      expect(back.model, model);
      expect(back.systemPrompt, 'be terse');
      expect(back.request, request);
    });

    test('refuses a missing field, a key it does not expect, or a '
        'non-object', () {
      for (final bad in <Object?>[
        {
          'account': 'anthropic-api',
          'model': 'claude-opus-5-5',
          'systemPrompt': 'be terse',
        },
        {
          'account': 'anthropic-api',
          'model': 'claude-opus-5-5',
          'systemPrompt': 'be terse',
          'request': 'hello',
          'caller': 'x',
        },
        'not an object',
      ]) {
        expect(
          () => ModelCall.fromJson(bad),
          throwsFormatException,
          reason: '$bad',
        );
      }
    });
  });

  group('read from a value that knows its path', () {
    test('a refusal inside names the whole path', () {
      for (final (text, path) in [
        (
          '{"settings":{"account":"anthropic-api","model":""}}',
          'settings.model',
        ),
        ('{"settings":5}', 'settings'),
        (
          '{"settings":{"account":"anthropic-api","model":"m","x":1}}',
          'settings',
        ),
      ]) {
        expect(
          () => ModelAndAccount.fromJson(
            JsonObject.decode(text).value('settings'),
          ),
          throwsA(
            isA<JsonFieldException>().having((e) => '${e.path}', 'path', path),
          ),
          reason: text,
        );
      }
    });

    test('a well-formed one reads as from a plain map', () {
      final value = JsonObject.decode(
        '{"settings":{"account":"anthropic-api","model":"claude-opus-5-5"}}',
      ).value('settings');
      expect(
        ModelAndAccount.fromJson(value),
        ModelAndAccount(account: account, model: model),
      );
    });
  });
}
