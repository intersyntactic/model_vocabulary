import 'dart:convert';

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

/// An image a tool answered with, such as a screenshot.
///
/// Its [format] is read from its bytes, never told, so a [ToolImage] is
/// always one of the [ImageFormat]s and says truly which. It holds the
/// image as its canonical base64, the form it takes on the wire.
final class ToolImage {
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

  final ImageFormat format;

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
