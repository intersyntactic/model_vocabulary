/// Effort: every level in [Effort.known], including one added later, must
/// read back from its own spelling.
library;

import 'package:checked_json/checked_json.dart';
import 'package:is_model_vocabulary/is_model_vocabulary.dart';
import 'package:test/test.dart';

void main() {
  test('every known level reads back from its own spelling', () {
    for (final e in Effort.known) {
      expect(Effort.parse(e.wire), e);
    }
  });

  group('ModelEfforts.fromJson', () {
    final high = Effort.parse('high')!;
    final low = Effort.parse('low')!;

    test('round-trips its levels and default', () {
      final back = ModelEfforts.fromJson(
        ModelEfforts([low, high], byDefault: high).toJson(),
      );
      expect(back.levels, [low, high]);
      expect(back.byDefault, high);
    });

    test('refuses a key it does not expect', () {
      expect(
        () => ModelEfforts.fromJson(
          JsonObject.decode('{"levels":["low"],"defualt":"low"}'),
        ),
        throwsA(isA<JsonFieldException>()),
      );
    });

    test('names the level it cannot read', () {
      expect(
        () => ModelEfforts.fromJson(
          JsonObject.decode('{"levels":["low","Loud"]}'),
        ),
        throwsA(
          isA<JsonFieldException>().having(
            (e) => '${e.path}',
            'path',
            'levels[1]',
          ),
        ),
      );
    });
  });
}
