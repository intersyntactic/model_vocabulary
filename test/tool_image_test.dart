import 'dart:convert';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart';

import 'package:is_content_id/is_content_id.dart';
import 'package:is_model_vocabulary/is_model_vocabulary.dart';
import 'package:test/test.dart';

void main() {
  final png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3];
  final jpeg = [0xFF, 0xD8, 0xFF, 0xE0, 0, 0x10];
  final gif = [...ascii.encode('GIF89a'), 1, 0];
  final webp = [
    ...ascii.encode('RIFF'),
    4,
    0,
    0,
    0,
    ...ascii.encode('WEBP'),
    ...ascii.encode('VP8 '),
  ];

  group('ToolImage', () {
    test('reads its format from its bytes', () {
      expect(ToolImage.fromBytes(png)!.format, ImageFormat.png);
      expect(ToolImage.fromBytes(jpeg)!.format, ImageFormat.jpeg);
      expect(ToolImage.fromBytes(gif)!.format, ImageFormat.gif);
      expect(
        ToolImage.fromBytes([...ascii.encode('GIF87a'), 0])!.format,
        ImageFormat.gif,
      );
      expect(ToolImage.fromBytes(webp)!.format, ImageFormat.webp);
      expect(ToolImage.fromBytes(png)!.format.mediaType, 'image/png');
    });

    test('is no image unless the bytes start with a known signature', () {
      for (final bad in [
        <int>[],
        ascii.encode('<svg xmlns="http://www.w3.org/2000/svg"/>'),
        png.sublist(0, 7),
        [...ascii.encode('RIFF'), 4, 0, 0, 0, ...ascii.encode('WAVE')],
        ascii.encode('RIFF'),
        [0xFF, 0xD8, 0xFF, 300],
        [0xFF, 0xD8, 0xFF, -1],
      ]) {
        expect(ToolImage.fromBytes(bad), isNull, reason: '$bad');
      }
    });

    test('keeps its bytes, whatever later happens to the source', () {
      final source = [...png];
      final image = ToolImage.fromBytes(source)!;
      source[8] = 99;
      image.bytes[9] = 99;
      expect(image.bytes, png);
    });

    test('read back from base64, reads its format from the bytes', () {
      for (final (bytes, format) in [
        (png, ImageFormat.png),
        (jpeg, ImageFormat.jpeg),
        (gif, ImageFormat.gif),
        (webp, ImageFormat.webp),
      ]) {
        expect(ToolImage.fromBase64(base64.encode(bytes))!.format, format);
      }
    });

    test('reads back only canonical base64', () {
      final image = ToolImage.fromBytes(png)!;
      final text = image.base64Text;
      expect(ToolImage.fromBase64(text), image);
      expect(ToolImage.fromBase64(text.replaceAll('=', '')), isNull);
      expect(ToolImage.fromBase64('not base64!'), isNull);
      expect(ToolImage.fromBase64(base64.encode(utf8.encode('hi'))), isNull);
      // `+` and `/` spelled URL-safe decode to the same bytes in Dart.
      final urlSafe = ToolImage.fromBytes([0xFF, 0xD8, 0xFF, 0xFB, 0xEF])!;
      expect(urlSafe.base64Text, contains('+'));
      expect(
        ToolImage.fromBase64(
          urlSafe.base64Text.replaceAll('+', '-').replaceAll('/', '_'),
        ),
        isNull,
      );
    });
  });

  group('ToolRan with images', () {
    ToolResult roundTrip(ToolResult r) =>
        ToolResult.fromJson(jsonDecode(jsonEncode(r.toJson())));

    test('round-trips, shown and withheld', () {
      final images = [
        ToolImage.fromBytes(png)!,
        WithheldImage.of(ToolImage.fromBytes(jpeg)!),
      ];
      final back = roundTrip(ToolRan.withImages('shot', images));
      expect(
        back,
        isA<ToolRan>()
            .having((r) => r.text, 'text', 'shot')
            .having((r) => r.images, 'images', images)
            .having((r) => [for (final i in r.images) i.format], 'formats', [
              ImageFormat.png,
              ImageFormat.jpeg,
            ]),
      );
    });

    test('with none, leaves the key out', () {
      expect(
        jsonEncode(const ToolRan('a').toJson()),
        '{"kind":"ran","text":"a"}',
      );
      expect(
        jsonEncode(ToolRan.withImages('a', const []).toJson()),
        '{"kind":"ran","text":"a"}',
      );
    });

    test('rides in the request and reads back to the same bytes', () {
      final request = ModelRequest(
        tools: const [],
        items: [
          const UserSaid('look'),
          AgentCalledTools(
            text: '',
            calls: [
              ToolCall(
                id: ToolCallId.parse('c1')!,
                name: CalledToolName.fromSent('screenshot'),
                input: ToolInput.parse('{}')!,
              ),
            ],
          ),
          ToolAnswered(
            callId: ToolCallId.parse('c1')!,
            result: ToolRan.withImages('', [ToolImage.fromBytes(png)!]),
          ),
        ],
      );
      final text = request.encode();
      expect(
        text,
        contains(
          '"images":[{"base64":"${base64.encode(png)}","kind":"shown"}]',
        ),
      );
      expect(ModelRequest.decode(text).encode(), text);
    });

    test('refuses images that are empty, not images, or not canonical', () {
      final id = ObjectId.of(utf8.encode('x')).hex;
      for (final images in [
        <Object>[],
        [base64.encode(png)],
        for (final text in [
          base64.encode(utf8.encode('plain text')),
          base64.encode(png).replaceAll('=', ''),
          '%%%',
        ])
          {'kind': 'shown', 'base64': text},
        {'kind': 'withheld', 'id': id.toUpperCase(), 'format': 'image/png'},
        {'kind': 'withheld', 'id': id, 'format': 'image/svg+xml'},
        {'kind': 'withheld', 'id': id},
        {'kind': 'hidden', 'id': id, 'format': 'image/png'},
        {'kind': 'shown', 'base64': base64.encode(png), 'id': id},
      ]) {
        expect(
          () => ToolResult.fromJson({
            'kind': 'ran',
            'text': 'a',
            'images': images,
          }),
          throwsFormatException,
          reason: '$images',
        );
      }
    });

    test('only a ran result carries images', () {
      expect(
        () => ToolResult.fromJson({
          'kind': 'failed',
          'text': 'a',
          'images': [ToolImage.fromBytes(png)!.toJson()],
        }),
        throwsFormatException,
      );
    });
  });

  group('WithheldImage', () {
    test('keeps the id and format of the image it stands for', () {
      final image = ToolImage.fromBytes(png)!;
      final withheld = WithheldImage.of(image);
      expect(withheld.id, ObjectId.of(Uint8List.fromList(png)));
      expect(withheld.id, image.id);
      expect(withheld.format, ImageFormat.png);
      expect(withheld, WithheldImage.of(ToolImage.fromBytes(png)!));
      expect(withheld, isNot(WithheldImage.of(ToolImage.fromBytes(jpeg)!)));
    });

    test('puts its id and format in the placeholder the model reads', () {
      final withheld = WithheldImage.of(ToolImage.fromBytes(jpeg)!);
      expect(withheld.placeholder, contains(withheld.id.hex));
      expect(withheld.placeholder, contains('image/jpeg'));
    });

    test('round-trips without its bytes', () {
      final withheld = WithheldImage.of(ToolImage.fromBytes(webp)!);
      final json = jsonEncode(withheld.toJson());
      expect(json, isNot(contains(base64.encode(webp))));
      expect(ImageInToolResult.fromJson(JsonObject.decode(json)), withheld);
    });
  });
}
