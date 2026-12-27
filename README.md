# is_model_vocabulary

The words a call to a language model is described in: the tools it is
offered and the calls it proposes, the input items of a request, what it
outputs and spends, how hard it is asked to work, and why it stopped. No
provider's JSON, and no `dart:io`. It depends on `checked_json`,
`is_content_id`, `is_logbook_vocabulary`, `is_account_vocabulary` and
`is_node_vocabulary`.

The model only ever *proposes* a call. A driver returns the proposal, and
the caller runs the action (after the flight director decides) and sends
the result back as an input item. No driver runs a tool.

```dart
import 'package:is_model_vocabulary/is_model_vocabulary.dart';

void main() {
  final effort = Effort.parse('xhigh');
  print(effort?.rank); // 3: its place among the levels this code knows
  print(StopReason.parse('tool_use').continuesLoop); // true
}
```

## What it has

- **`ToolName`**: the name a tool is offered under, 1 to 64 of `a-zA-Z0-9_-`,
  the rule both the Messages API and the Responses API impose. Made with
  `ToolName.of` for a name written in code, or `ToolName.parse`, which
  returns null for a name that breaks it.
- **`OfferedTool`**: a tool as the model is shown it, its `name`,
  `description` and `inputSchema`.
- **`ToolCall`**: one call the model proposed, with its `ToolCallId` (the
  provider's id, echoed back, so parsed loosely), a `CalledToolName` and
  its `ToolInput`. The name is `WellFormedName` or `IllFormedName`, never
  refused: a model can call a tool it wasn't offered, and the caller
  answers that like any other unknown name. The input is the JSON text the
  driver encoded once, passed on byte for byte.
- **`ModelInputItem`**: one item of a request's input, something said or
  a marker: `UserSaid`, `AgentSaid`, `AgentCalledTools` (at least one
  call, with an optional `ProviderContinuation`), `ToolAnswered`, whose
  `ToolResult` is `ToolRan`, `ToolFailed` or `ToolRefused`, or
  `NamedToolsDefined`. `ToolRefused` means nothing ran.
- **`ImageInToolResult`**: an image in a `ToolRan`, shown or withheld. A
  `ToolImage` is shown: its bytes, as canonical base64, with the
  `ImageFormat` read from them. A `WithheldImage` stands for one that was
  shown before: only its `id` (the sha256 of its bytes, an `ObjectId` from
  [is_content_id](https://pub.dev/packages/is_content_id)) and its format,
  made only from the `ToolImage` it replaces. Its `placeholder` is the text
  every driver gives the model in the image's place, naming the id so the
  model can ask to see it again.
- **`ModelRequest`**: the `tools` the model is shown in full, the
  `namedTools` it knows only by name, and the input `items` so far, encoded to
  the `request` text the flight director checks by sha256. Equal requests
  encode to equal bytes, so a replay matches. A named tool still carries its whole
  definition; a `NamedToolsDefined` item says where some become defined.
  How a driver carries that out is its own business: Anthropic's can send
  them all up front with `defer_loading` and add them with `tool_addition`,
  while another can list the names in a prompt. Being defined grants
  nothing.
- **`ModelOutput`**: `FinishedModelOutput`, `CutOffModelOutput`, or
  `ProposedToolCalls`
  (the model stopped to have tools run), each with its `ModelUsage`.
- **`ProviderContinuation`**: provider items a call must be followed by,
  such as encrypted reasoning, echoed back unchanged. It is the one part of
  a request nobody but the provider can read: the flight director's sha256
  check keeps it intact, but an audit of what was sent can't read what it
  says.

- **`ModelName`**: which model a call goes to, made only by `parse`.
  **`ModelAndAccount`** pairs it with the `Account` from
  [is_account_vocabulary](https://pub.dev/packages/is_account_vocabulary)
  that the call goes out under (never the secret, which the driver holds).
- **`ModelCall`**: an account, a model, and the system prompt and request
  the flight director granted, verbatim, as the JSON sent to a model
  driver. The driver reports each piece of the output as it streams as a
  **`ModelTextArriving`**, never recorded (deprecated: use the next two).
- **`ModelTextPiece`** and **`ModelTextRetracted`**: the two cases of
  `ModelTextStreamEntry`, logbook entries a model driver writes while a call
  is still answering: the text that arrived since the last entry, or the
  withdrawal of all of the call's text so far. Each names the call's
  `proposed` and `decision`, the `nonce` of the driver process writing it,
  and its `seq` among that call's entries under that nonce. A run of a call
  starts with a retraction at 0, so a piece's `seq` is at least 1. Writing one sends nothing: the flight
  director decides what goes out, and in what order.

Every `fromJson` is strict: a key it doesn't expect is refused.
- **`Effort`**: how hard a model is asked to work. Open, because providers
  add levels; `Effort.known` holds the ones this code knows, lowest first.
- **`ModelEfforts`**: the levels one model takes, and the one it works at
  when a request names none.
- **`StopReason`**: why the model stopped, a closed set with an explicit
  `unknown`, so a reason a provider adds later makes every switch say what
  to do with it.

What a provider's JSON calls each of these, and how a request carries an
effort level, is the provider's client's to say, not this package's.

## License

Apache-2.0.
