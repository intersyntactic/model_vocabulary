import 'package:checked_json/checked_json.dart';

import 'object_of.dart';

/// A piece of the model's reply as it arrives. Never recorded: only the
/// whole reply, once the call is over, is kept.
final class ReplyArriving {
  const ReplyArriving(this.text);

  final String text;

  JsonObject toJson() => .of({'kind': 'replyArriving', 'text': text});

  /// [json] as a piece of a reply; any other kind, or a key it doesn't
  /// expect, is a [FormatException] naming the field.
  factory ReplyArriving.fromJson(Object? json) {
    final j = objectOf(json, 'a piece of a reply');
    return j.strictly((r) {
      // wire-ok: this is the wire; fromJson pairs with toJson above
      if (r.string('kind') != 'replyArriving') {
        throw JsonFieldException.at(j.path.named('kind'), '"replyArriving"');
      }
      return ReplyArriving(r.string('text'));
    });
  }
}
