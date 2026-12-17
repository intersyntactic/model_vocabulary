import 'package:checked_json/checked_json.dart';
import 'package:is_account_vocabulary/is_account_vocabulary.dart';

import 'object_of.dart';

/// A model this machine can call, by id, such as `claude-opus-5-5`.
final class ModelName {
  const ModelName._(this.value);

  /// [raw] as a model's id, or null when it is blank or holds whitespace.
  static ModelName? parse(String raw) =>
      raw.isEmpty || raw.contains(RegExp(r'\s')) ? null : ModelName._(raw);

  final String value;

  @override
  bool operator ==(Object other) => other is ModelName && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// A [model] and the [account] it is called under, such as a starting
/// model a trajectory begins with.
final class ModelAndAccount {
  const ModelAndAccount({required this.account, required this.model});

  final Account account;
  final ModelName model;

  JsonObject toJson() => .of({'account': account.name, 'model': model.value});

  /// [json] as a model and account; a key it doesn't expect, or a name that
  /// breaks its rule, is a [FormatException] naming the field.
  factory ModelAndAccount.fromJson(Object? json) {
    return objectOf(json, 'a model and account').strictly(
      (r) =>
          ModelAndAccount(account: accountFromJson(r), model: modelFromJson(r)),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ModelAndAccount &&
      other.account == account &&
      other.model == model;

  @override
  int get hashCode => Object.hash(account, model);

  @override
  String toString() => '$model under $account';
}

/// [r]'s `account`, refused when it isn't an account's name.
Account accountFromJson(RecordingJsonReader r) =>
    r.parsed('account', Account.parse, const WantedPhrase('an account'));

/// [r]'s `model`, refused when it isn't a model's id.
ModelName modelFromJson(RecordingJsonReader r) =>
    r.parsed('model', ModelName.parse, const WantedPhrase('a model id'));
