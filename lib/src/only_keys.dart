import 'package:checked_json/checked_json.dart';

/// Throws a [JsonFieldException] at [j] when it holds a key not in [keys]:
/// every decoder here is strict. The refusal lists [keys], never the key it
/// found, since that is the sender's text.
void onlyKeys(JsonObject j, Set<String> keys) {
  if (j.keys.any((key) => !keys.contains(key))) {
    throw JsonFieldException.at(
      j.path,
      'an object with no key but ${keys.join(', ')}',
    );
  }
}

/// [json] as a JSON object, or a [FormatException] saying it should have
/// been [what]. A [JsonValue] keeps the path it was read by, so a refusal
/// anywhere inside names the whole path (`settings.model`).
JsonObject objectOf(Object? json, String what) => switch (json) {
  final JsonValue v => v.asObject(),
  _ => JsonObject.parse(json) ?? (throw FormatException('not $what')),
};

/// [json] as a JSON object holding no key but [keys], or a
/// [FormatException] saying it should have been [what].
JsonObject objectOnly(Object? json, String what, Set<String> keys) {
  final j = objectOf(json, what);
  onlyKeys(j, keys);
  return j;
}
