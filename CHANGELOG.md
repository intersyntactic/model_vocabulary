# Changelog

## 0.11.1

- **`ModelTextPiece`** and **`ModelTextRetracted`**, the cases of the sealed
  `ModelTextStreamEntry`: the logbook entries a model driver writes to stream
  a call's text, `model-text-piece` and `model-text-retracted`. Each holds
  `proposed`, `decision`, the driver process's `TakeNonce` and a `seq`
  counted from 0 for each call under it. A run of a call starts with a
  retraction, so a piece's `seq` is at least 1. A piece's text is never
  empty and never holds half a surrogate pair or a noncharacter.
- **Deprecated:** `ModelTextArriving`, which those replace.
- Needs `checked_json` ^0.7.5.
- Needs `is_account_vocabulary` ^0.3.0, whose `Account` is unchanged.
- Adds dependencies on `is_logbook_vocabulary` ^0.12.0 and
  `is_node_vocabulary` ^0.1.0, neither re-exported.

## 0.11.0

- **Breaking:** an image in a `ToolRan` is an `ImageInToolResult`, shown
  (`ToolImage`) or withheld (`WithheldImage`), so an agent loop can show the
  model an image once and give later calls only its id. `ToolRan.images` is
  a `List<ImageInToolResult>`, and `ToolRan.withImages` takes one; a
  `List<ToolImage>` still fits it. A driver now switches on each image.
- **`WithheldImage`** holds the image's `id`, the sha256 of its bytes as
  `is_content_id`'s `ObjectId`, and its `ImageFormat`. It is made only by
  `WithheldImage.of(toolImage)` or read back from JSON. `placeholder` is the
  text a driver gives the model in its place.
- **`ToolImage.id`** is the sha256 of its bytes, and
  **`ImageFormat.parse`** reads a media type back.
- **Breaking (JSON):** each entry of a ran result's `images` is an object:
  `{"kind":"shown","base64":…}` or
  `{"kind":"withheld","id":<hex>,"format":<media type>}`.
- Adds a dependency on `is_content_id` ^0.2.1, not re-exported.
- **Breaking:** `ModelEfforts.fromJson` is strict, as every other
  `fromJson` here already was: a key it doesn't expect is refused.

## 0.10.0

- **Breaking:** `ModelAccountName` is gone. `ModelAndAccount.account` and
  `ModelCall.account` are `Account` from `is_account_vocabulary`, which this
  package now depends on and does not re-export. The name rule and the JSON
  are the same as in 0.9.0, except that a refused name is now `an account`.

## 0.9.0

- **Breaking:** a model sign-in is now a model account, so "sign-in" no
  longer means two things across the vocabularies. `ModelSignInName` is now
  `ModelAccountName`, and `ModelAndSignIn` is now `ModelAndAccount`.
  `ModelAndAccount.signIn` and `ModelCall.signIn` are now `.account`, and the
  JSON key `signIn` is now `account` in both. The names themselves are the
  same strings, so `anthropic-api` stays `anthropic-api`.

## 0.8.0

- **Breaking:** `ModelReply` is now `ModelOutput`, `FinishedReply` is
  `FinishedModelOutput` and `CutOffReply` is `CutOffModelOutput`. The model's
  answer is its output; a post is what the agent sends into a conversation.
  The JSON is unchanged, except that a refusal names `a model output`.
- **Breaking:** `ModelTurn` is now `ModelInputItem`, and
  `ModelRequest.turns` is now `ModelRequest.items`. In the `request` text
  the key `turns` is now `items`, so refusals read
  `items[1].result.images[0]`. An item is something said (`UserSaid`,
  `AgentSaid`, `AgentCalledTools`, `ToolAnswered`) or a marker
  (`NamedToolsDefined`). The case classes keep their names.
- **Breaking:** `AsksTheModel` is gone. Nothing implements it, and it was
  the only use of `is_outcome_vocabulary`, so that dependency is gone too.
- **Breaking:** `ReplyArriving` is now `ModelTextArriving`, and its wire kind
  `replyArriving` is now `modelTextArriving`. It carries only the model's
  text, never a tool call or reasoning, and that text may be narration
  before a tool call rather than an answer.
- **Breaking:** on `checked_json` ^0.7.0. `JsonObject` is in this package's
  API. Every `toJson` now writes its keys sorted, and a whole double as the
  int it equals (`0.0` is `0`), so the `request` text and every encoded
  value change bytes. A whole number from 2^53 to 1e21, a lone surrogate or
  noncharacter, and more than a million values are now refused.

## 0.7.2

- Every decoder reads through `JsonObject.strictly`, so the fields it reads
  are the fields it allows, with no second list to keep in step. It accepts
  exactly what 0.7.1 did. An unexpected key is now refused as "not limited
  to the fields its decoder reads (1 more)" rather than by listing the keys
  allowed, and only after every field it does read has been checked, so a
  message wrong in both ways is refused for the field first.

## 0.7.1

- On `is_outcome_vocabulary` ^0.4.0: the `NothingRan` and `StoppedPartway`
  of an `Outcome<ModelReply>` may carry `whatWouldFixIt`. That release only
  adds, and nothing here re-exports it, so this is a patch.

## 0.7.0

- **Breaking:** on `checked_json` ^0.6.0 and `is_outcome_vocabulary`
  ^0.3.0. `JsonObject` is in this package's API, and a refusal is now a
  `JsonFieldException` with a `path`, not a `field`.
- A refusal names the whole path to what it refuses:
  `turns[1].result.images[0]`, not `images`. Every `fromJson` that takes an
  `Object?` also takes a checked_json `JsonValue`, and keeps its path, so
  `ModelAndSignIn.fromJson(json.value('settings'))` refuses as
  `settings.model` with no prefix added by the caller.
- No refusal repeats what the sender wrote: an unexpected key is refused by
  listing the keys expected, a value that isn't an object is refused by
  what it should have been, and a repeated or unknown tool name is refused
  without the name.

## 0.6.1

- `ToolRan.withImages`: a tool's answer can carry images, such as a
  screenshot, as `ToolImage`s. A `ToolImage` is made only from bytes that
  start with a PNG, JPEG, GIF or WebP signature, and its `ImageFormat` is
  read from them, never passed in. On the wire each is canonical base64,
  inside the request text, so the airlock's hash of that text covers it.
- A result without images encodes to exactly the bytes it did before. A
  reader older than 0.6.1 refuses a result that carries them, so a loop
  sends images only once every reader of its requests is on 0.6.1.

## 0.6.0

- **Breaking:** on `is_outcome_vocabulary` ^0.2.0, whose `Outcome` is in
  this package's API. No code changed. A dependent still on
  `is_outcome_vocabulary` ^0.1.0 stays on 0.5.x.

## 0.5.2

- `ModelReply.planUsage`: the latest plan state the provider reported with
  a reply, as a `PlanUsage`: an overall `PlanStatus` and a `PlanWindow` for
  each rolling window, named by its length and, for a limit narrower than
  the plan's general one, a `PlanLimitName`, rather than by a provider's
  name for it. Null when the provider reported none. A reply without one
  encodes to exactly the bytes it did before; a reader older than 0.5.2
  refuses a reply that carries one, so a driver fills it only once every
  reader of its replies is on 0.5.2.

## 0.5.1

- On `checked_json` ^0.5.0, which only adds to 0.4.0. No code changed.

## 0.5.0

- **Breaking:** `ModelTurn` has a fifth case, `NamedToolsDefined`, so an
  exhaustive switch over it needs a new arm.
- `ModelRequest.namedTools`: tools the model is told only the names of,
  each with its full definition, so a driver that hides a tool rather than
  leaving it out (Anthropic's `defer_loading`) has what it must send. A
  `NamedToolsDefined` turn marks where some of them become defined, in the
  conversation rather than by changing the lists, so a driver can add them
  without editing what it already sent. Neither grants anything.
- `ModelRequest` refuses a name offered twice, and a `NamedToolsDefined`
  naming a tool not still known only by name, listing one twice, or coming
  anywhere but right after the person spoke or a tool answered with every
  call answered. A request with no named tools encodes to the same bytes as
  before.
- A 0.4 reader refuses `namedTools` and the new turn, so anything that reads
  a request moves to 0.5 before any loop writes a named tool.
- From `is_effects`: `ModelSignInName`, `ModelName`, `ModelAndSignIn`, the
  `AsksTheModel` interface (no longer marking itself `CarriesOutActions`),
  and the envelope sent to it, now a `ModelCall` class. Each reads and
  writes JSON the way this package does: `ModelAndSignIn` and `ModelCall`
  have `toJson` and a strict `fromJson`, and the two names are written as
  their strings and read with `parse`. Unlike `is_effects`'
  `decodeModelCall`, `ModelCall.fromJson` refuses a key it doesn't expect,
  so if `ModelCall` ever gains a field, the drivers must be deployed before
  the airlock sends it.
- `ReplyArriving`, a piece of the model's reply as it streams, moves here
  from `is_effects`' `Progress`, keeping its JSON
  `{"kind": "replyArriving", "text": ...}`. `AsksTheModel.askTheModel`
  reports through `void Function(ReplyArriving piece)` rather than a
  `Report` that could carry a program's printed line too.
- Depends on `is_outcome_vocabulary` ^0.1.0, for the `Outcome` that
  `AsksTheModel` returns.

## 0.4.0

- **Breaking:** on `checked_json` ^0.4.0. Every `JsonObject` this package
  hands out or takes, such as `OfferedTool.inputSchema`, `ToolInput.object`
  and each `toJson`, can't be changed at any depth, and two of them are
  equal when their fields are equal. A dependent has to move to
  `checked_json` ^0.4.0 as well.

## 0.3.0

- **Breaking:** on `checked_json` ^0.3.0. `ToolInput.parse`,
  `ProviderContinuation.parse` and `ModelRequest.decode` refuse text that
  names a key twice in one object, or has an integer past 2^53 - 1, where
  they used to keep the last value without a word.

## 0.2.0

- The tools vocabulary of
  https://github.com/intersyntactic/effects/issues/30: `ToolCallId`,
  `CalledToolName` (`WellFormedName`, `IllFormedName`), `ToolInput`,
  `ProviderContinuation`, `ToolCall`, `ToolResult` (`ToolRan`,
  `ToolFailed`, `ToolRefused`), `ModelTurn` (`UserSaid`, `AgentSaid`,
  `AgentCalledTools`, `ToolAnswered`) and `ModelRequest`, the `request`
  text a model call carries.
- `ModelReply` and `ModelUsage` move here from `is_effects`, which
  re-exports them, and `ModelReply` gains `ProposedToolCalls`. The replies
  that existed keep their exact JSON. `ProposedToolCalls` nests under
  `proposedToolCalls` with no `text` beside it, so a reader built before it
  existed refuses it instead of reading it as a finished reply.

## 0.1.0

- `ToolName`, a name a tool is offered under, made only by `parse`.
- `OfferedTool`: a tool as the model is shown it, with `toJson` and a strict
  `fromJson`.
- `Effort`, `ModelEfforts` and `StopReason`.
