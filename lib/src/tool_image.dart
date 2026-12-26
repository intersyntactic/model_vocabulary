import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_content_id/is_content_id.dart';

/// An image format a tool result may carry, read from the image's own
/// first bytes.
enum ImageFormat {
  png('image/png'),
  jpeg('image/jpeg'),
  gif('image/gif'),
  webp('image/webp');

  const ImageFormat(this.mediaType);

  /// The format's IANA media type, as providers spell it.
  final String mediaType;

  /// The format whose [mediaType] is [text], or null for none of these.
  static ImageFormat? parse(String text) {
    for (final format in values) {
      if (format.mediaType == text) return format;
    }
    return null;
  }

  /// The format [bytes] start with, or null when they start with none of
  /// these.
  static ImageFormat? of(List<int> bytes) {
    bool startsWith(List<int> signature, [int at = 0]) {
      if (bytes.length < at + signature.length) return false;
      for (var i = 0; i < signature.length; i++) {
        if (bytes[at + i] != signature[i]) return false;
      }
      return true;
    }

    if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return png;
    }
    if (startsWith(const [0xFF, 0xD8, 0xFF])) return jpeg;
    if (startsWith(ascii.encode('GIF87a')) ||
        startsWith(ascii.encode('GIF89a'))) {
      return gif;
    }
    if (startsWith(ascii.encode('RIFF')) &&
        startsWith(ascii.encode('WEBP'), 8)) {
      return webp;
    }
    return null;
  }
}

/// An image in a tool's answer: shown to the model ([ToolImage]), or
/// withheld from it ([WithheldImage]), which leaves its [id] and [format]
/// so the model can ask to see it again.
sealed class ImageInToolResult {
  const ImageInToolResult();

  /// The sha256 of the image's bytes.
  ObjectId get id;

  ImageFormat get format;

  JsonObject toJson() => switch (this) {
    ToolImage(:final base64Text) => .of({
      'kind': 'shown',
      'base64': base64Text,
    }),
    WithheldImage(:final id, :final format) => .of({
      'kind': 'withheld',
      'id': id.hex,
      'format': format.mediaType,
    }),
  };

  factory ImageInToolResult.fromJson(JsonObject j) =>
      // wire-ok: this is the wire; fromJson pairs with toJson above
      j.strictly(
        (r) => switch (r.stringOrNull('kind')) {
          'shown' => r.parsed(
            'base64',
            ToolImage.fromBase64,
            const WantedPhrase('base64 PNG, JPEG, GIF or WebP'),
          ),
          'withheld' => WithheldImage._(
            r.parsed(
              'id',
              ObjectId.parse,
              const WantedPhrase('a sha256 in lower-case hex'),
            ),
            r.parsed(
              'format',
              ImageFormat.parse,
              const WantedPhrase(
                'image/png, image/jpeg, image/gif or image/webp',
              ),
            ),
          ),
          _ => throw JsonFieldException.at(
            j.path.named('kind'),
            const WantedPhrase('"shown" or "withheld"'),
          ),
        },
      );
}

/// An image a tool answered with, such as a screenshot, shown to the model.
///
/// Its [format] is read from its bytes, never told, so a [ToolImage] is
/// always one of the [ImageFormat]s and says truly which. It holds the
/// image as its canonical base64, the form it takes on the wire.
final class ToolImage extends ImageInToolResult {
  const ToolImage._(this.base64Text, this.format);

  /// [bytes] as an image, or null unless every value is a byte (0 to 255)
  /// and they start with the signature of one of the [ImageFormat]s. Only
  /// the signature is checked, not that the rest decodes.
  static ToolImage? fromBytes(List<int> bytes) {
    // Read once, so the signature checked is the one stored.
    final snapshot = List<int>.of(bytes, growable: false);
    if (snapshot.any((b) => b < 0 || b > 255)) return null;
    if (ImageFormat.of(snapshot) case final format?) {
      return ToolImage._(base64.encode(snapshot), format);
    }
    return null;
  }

  /// [text] as base64 of an image, or null when it is not canonical
  /// base64 (padded, standard alphabet, as [base64Text] is written) or not
  /// an image.
  static ToolImage? fromBase64(String text) {
    final List<int> bytes;
    try {
      bytes = base64.decode(text);
    } on FormatException {
      return null;
    }
    // One image has one spelling, so a replay matches byte for byte.
    if (base64.encode(bytes) != text) return null;
    if (ImageFormat.of(bytes) case final format?) {
      return ToolImage._(text, format);
    }
    return null;
  }

  /// The image as padded standard base64.
  final String base64Text;

  @override
  final ImageFormat format;

  @override
  ObjectId get id => ObjectId.of(base64.decode(base64Text));

  /// The image's bytes, decoded afresh on each read.
  List<int> get bytes => base64.decode(base64Text);

  @override
  bool operator ==(Object other) =>
      other is ToolImage && other.base64Text == base64Text;

  @override
  int get hashCode => base64Text.hashCode;

  @override
  String toString() =>
      'ToolImage(${format.mediaType}, ${base64Text.length} base64 chars)';
}

/// An image the model was shown once and is shown no longer: its [id] and
/// [format], without its bytes.
///
/// Made only from the [ToolImage] it stands for, or read back from JSON, so
/// each one names an image that was shown.
final class WithheldImage extends ImageInToolResult {
  const WithheldImage._(this.id, this.format);

  /// [image], withheld.
  factory WithheldImage.of(ToolImage image) =>
      WithheldImage._(image.id, image.format);

  @override
  final ObjectId id;

  @override
  final ImageFormat format;

  /// What the model reads in the image's place, the same from every driver.
  String get placeholder =>
      '[${format.mediaType} image $id, shown earlier and withheld since; '
      'ask for it by this id to see it again]';

  @override
  bool operator ==(Object other) =>
      other is WithheldImage && other.id == id && other.format == format;

  @override
  int get hashCode => Object.hash(id, format);

  @override
  String toString() => 'WithheldImage(${format.mediaType}, $id)';
}
