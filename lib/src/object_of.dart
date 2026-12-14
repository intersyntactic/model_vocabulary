import 'package:checked_json/checked_json.dart';

/// [json] as a JSON object, or a [FormatException] saying it should have
/// been [what]. A [JsonValue] keeps the path it was read by, so a refusal
/// anywhere inside names the whole path (`settings.model`).
JsonObject objectOf(Object? json, String what) => switch (json) {
  final JsonValue v => v.asObject(),
  _ => JsonObject.parse(json) ?? (throw FormatException('not $what')),
};
