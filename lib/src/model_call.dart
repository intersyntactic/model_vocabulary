import 'package:checked_json/checked_json.dart';
import 'package:is_account_vocabulary/is_account_vocabulary.dart';

import 'model_names.dart';
import 'object_of.dart';

/// One call to the model, as it is sent to a model driver: the
/// [account] and [model] the flight director decided on, and the
/// [systemPrompt] and [request] it granted, each the exact bytes, verbatim.
final class ModelCall {
  const ModelCall({
    required this.account,
    required this.model,
    required this.systemPrompt,
    required this.request,
  });

  final Account account;
  final ModelName model;
  final String systemPrompt;
  final String request;

  JsonObject toJson() => .of({
    'account': account.name,
    'model': model.value,
    'systemPrompt': systemPrompt,
    'request': request,
  });

  /// [json] as a model call; a missing field, a key it doesn't expect, or a
  /// name that breaks its rule is a [FormatException] naming the field. So
  /// a field added here must reach every driver before anything sends it.
  factory ModelCall.fromJson(Object? json) {
    return objectOf(json, 'a model call').strictly(
      (r) => ModelCall(
        account: accountFromJson(r),
        model: modelFromJson(r),
        systemPrompt: r.string('systemPrompt'),
        request: r.string('request'),
      ),
    );
  }
}

/// A piece of the model's text as it streams: text only, never a tool call
/// or reasoning. Never recorded: only the whole output, once the call is
/// over, is kept.
@Deprecated('Write each piece to the logbook as a ModelTextPiece.')
final class ModelTextArriving {
  const ModelTextArriving(this.text);

  final String text;

  JsonObject toJson() => .of({'kind': 'modelTextArriving', 'text': text});

  /// [json] as a piece of the model's text; any other kind, or a key it doesn't
  /// expect, is a [FormatException] naming the field.
  factory ModelTextArriving.fromJson(Object? json) {
    final j = objectOf(json, "a piece of the model's text");
    return j.strictly((r) {
      // wire-ok: this is the wire; fromJson pairs with toJson above
      if (r.string('kind') != 'modelTextArriving') {
        throw JsonFieldException.at(
          j.path.named('kind'),
          const WantedPhrase('"modelTextArriving"'),
        );
      }
      return ModelTextArriving(r.string('text'));
    });
  }
}
