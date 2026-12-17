import 'package:checked_json/checked_json.dart';

import 'object_of.dart';

/// One of the person's model accounts, by name, such as `anthropic-api`.
/// Never the secret: the driver holds that, so it reaches neither a tool
/// nor the logbook.
final class ModelAccountName {
  const ModelAccountName._(this.name);

  /// [raw] as a model account's name, or null unless it is lowercase
  /// letters, digits, `-` and `_`, starting with a letter or digit.
  static ModelAccountName? parse(String raw) =>
      _rule.hasMatch(raw) ? ModelAccountName._(raw) : null;

  static final _rule = RegExp(r'^[a-z0-9][a-z0-9_-]*$');

  final String name;

  @override
  bool operator ==(Object other) =>
      other is ModelAccountName && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => name;
}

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

  final ModelAccountName account;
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

/// [r]'s `account`, refused when it isn't a model account's name.
ModelAccountName accountFromJson(RecordingJsonReader r) => r.parsed(
  'account',
  ModelAccountName.parse,
  const WantedPhrase('a model account'),
);

/// [r]'s `model`, refused when it isn't a model's id.
ModelName modelFromJson(RecordingJsonReader r) =>
    r.parsed('model', ModelName.parse, const WantedPhrase('a model id'));
