import 'dart:convert';

import 'package:is_model_vocabulary/is_model_vocabulary.dart';
import 'package:test/test.dart';

void main() {
  final resets = DateTime.utc(2026, 12, 1, 3);
  PlanUsage plan() => PlanUsage.of(
    status: PlanStatus.allowed,
    windows: [
      PlanWindow.of(
        length: const Duration(hours: 5),
        used: 0.25,
        resetsAt: resets,
        status: PlanStatus.allowed,
      ),
      PlanWindow.of(
        length: const Duration(days: 7),
        used: 0,
        resetsAt: resets.add(const Duration(days: 6)),
      ),
    ],
  );

  ModelOutput roundTrip(ModelOutput reply) =>
      ModelOutput.fromJson(jsonDecode(jsonEncode(reply.toJson())));

  group('PlanUsage', () {
    test('round-trips on every kind of reply', () {
      for (final reply in [
        FinishedModelOutput(text: 'done', planUsage: plan()),
        CutOffModelOutput(text: 'do', planUsage: plan()),
        ProposedToolCalls(
          text: '',
          calls: [
            ToolCall(
              id: ToolCallId.parse('c1')!,
              name: CalledToolName.fromSent('read'),
              input: ToolInput.parse('{}')!,
            ),
          ],
          planUsage: plan(),
        ),
      ]) {
        expect(roundTrip(reply).planUsage, plan());
      }
    });

    test('a reply without one encodes as before', () {
      expect(const FinishedModelOutput(text: 'done').toJson(), 'done');
      expect(
        const FinishedModelOutput(text: 'done', planUsage: null).toJson(),
        'done',
      );
      expect(
        jsonEncode(const CutOffModelOutput(text: 'do').toJson()),
        '{"text":"do","incomplete":true}',
      );
    });

    test('a finished reply with only plan usage is an object', () {
      final json = FinishedModelOutput(
        text: 'done',
        planUsage: plan(),
      ).toJson();
      expect(json, isA<Map<String, Object?>>());
      expect(
        roundTrip(FinishedModelOutput(text: 'done', planUsage: plan())),
        isA<FinishedModelOutput>(),
      );
    });

    test('wire form', () {
      expect(
        jsonEncode(plan().toJson()),
        jsonEncode({
          'status': 'allowed',
          'windows': [
            {
              'minutes': 300,
              'resetsAt': resets.millisecondsSinceEpoch ~/ 1000,
              'status': 'allowed',
              'used': 0.25,
            },
            {
              'minutes': 10080,
              'resetsAt':
                  resets.add(const Duration(days: 6)).millisecondsSinceEpoch ~/
                  1000,
              // A whole double is written as the int it equals.
              'used': 0,
            },
          ],
        }),
      );
    });

    test('refuses an invalid window', () {
      for (final (length, used) in [
        (Duration.zero, 0.5),
        (const Duration(seconds: 90), 0.5),
        (const Duration(hours: 5), -0.1),
        (const Duration(hours: 5), double.nan),
        (const Duration(hours: 5), double.infinity),
      ]) {
        expect(
          () => PlanWindow.of(length: length, used: used, resetsAt: resets),
          throwsArgumentError,
        );
      }
    });

    test('a window may be over, and may leave out length and reset', () {
      final w = PlanWindow.of(length: null, used: 1.2, resetsAt: null);
      expect(w.toJson().toString(), '{used: 1.2}');
      expect(PlanWindow.fromJson(w.toJson()), w);
    });

    test('refuses two windows of one limit and length', () {
      PlanWindow w({PlanLimitName? limit}) => PlanWindow.of(
        limit: limit,
        length: const Duration(hours: 5),
        used: 0,
        resetsAt: resets,
      );
      expect(
        () => PlanUsage.of(status: null, windows: [w(), w()]),
        throwsArgumentError,
      );
      expect(
        () => PlanUsage.fromJson({
          'windows': [w().toJson(), w().toJson()],
        }),
        throwsFormatException,
      );
      final opus = w(limit: PlanLimitName.parse('opus'));
      final both = PlanUsage.of(status: null, windows: [w(), opus]);
      expect(PlanUsage.fromJson(both.toJson()), both);
    });

    test('a limit name is not empty and has no space at either end', () {
      expect(PlanLimitName.parse('codex_other')?.value, 'codex_other');
      for (final bad in ['', ' opus', 'opus ']) {
        expect(PlanLimitName.parse(bad), isNull);
      }
    });

    test('refuses bad JSON', () {
      for (final json in <Map<String, Object?>>[
        {'windows': <Object?>[], 'extra': 1},
        {'status': 'fine', 'windows': <Object?>[]},
        {
          'windows': [
            {'minutes': 300, 'used': -1, 'resetsAt': 0},
          ],
        },
        {
          'windows': [
            {'limit': '', 'used': 0},
          ],
        },
        {
          'windows': [
            {'minutes': 300, 'used': 0, 'resetsAt': 9000000000000},
          ],
        },
      ]) {
        expect(
          () => PlanUsage.fromJson(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });
  });
}
