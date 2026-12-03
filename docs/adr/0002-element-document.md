# ADR-0002: The screen document v1

Status: accepted

## Context

ADR-0001 decided that the content document is the contract between a host and
this runtime, that it is JSON, that it carries a `schema_version`, and that a
content kind is a document shape, a resolved shape, a registry and a corpus
capability. This record decides the document of the one kind v1 ships, the
screens kind: the envelope, what a screen is, what a node is, and what a
resolved screen is. It decides nothing about any other kind.

A document exists so that a host can declare what a visitor is shown without
declaring how it is shown, and so that a second runtime in another language can
be held to the same answer. Everything below is therefore written as a rule
about the document, not about a renderer and not about Elixir.

The public fixture `priv/fixtures/signup_screens.json` in `statifier_examples`
(read at `9d288c9`) is the shape a host already authors by hand: an envelope, a
`metadata` block, three screens of a signup wizard, and eighteen nodes over four
types, with a key on every node, a condition on six of them, one `format`, and
Liquid output in four strings. It is the worked case this record has to admit.

The second piece of public evidence is `docs/spikes/element-editor-spike.md` in
`statifier_blocks` (added by that repository's PR 465; present at `cdfbc6c`),
which re-authored that fixture in an editor vocabulary that had no screen
container and no per-node key, condition, write or format. Its measurement is
what makes this record's rules non-obvious: 64 fields walked, 39 carried, 25
lost, with the editor reporting zero findings for every loss. The losses were a
node key on anything that was not a question, every condition, every write,
the one `format`, and the screen container itself - the fixture is one document
holding three screens, and what came back was three documents, each rooted at a
heading, with each screen's key homeless and the envelope gone. Two smaller
findings in the same document bear on rules below: a required presentation field
the fixture had no value for, so buttons were given a style to clear a finding;
and one concept that survived under a different spelling, which is why the
vocabulary rules below are stated rather than assumed.

A vocabulary can lose a third of a document and say nothing. That is the failure
this record is written against: what a document may carry is enumerated, and
what it may not is refused loudly.

## Decision

**A document is a JSON object with an envelope and screens.** The envelope is
`schema_version`, an integer, `1` in this version; `kind`, a string, optional;
`id`, a string that names the document; and `metadata`, an object. `metadata`
carries `name`, `description` and `domain` as strings and is otherwise an open
map: a host may put what it likes beside them, and this package neither
interprets nor refuses the extras. A document with no `screens` is refused.

**`kind` names the content kind the document belongs to, and it defaults to
`screens` when absent.** A document that omits `kind` is a screen document, so
every document authored before kinds existed is still admitted unchanged. A
`kind` the registry of kinds does not know is an admit finding,
`document.unknown_kind`, naming the value; it is not passed through silently,
because a document resolved by the wrong kind's rules is worse than a document
refused. The decided `kind` is carried through to the resolved document, so a
host holding a resolved document can tell what it is holding without the
document it came from.

**`screens` is the screens kind's body key, and every other kind carries its
own.** The key that holds a kind's content is the kind's to name; nothing here
reserves a shared body key across kinds, and a second kind's record names its
own.

**A screen is `key`, `title` and `nodes`.** `nodes` is an ordered list, and the
order is the order the visitor is shown. A screen with an empty `nodes` list is
admitted: a screen whose every node is conditional may legitimately resolve to
nothing, and refusing the empty list at admit time would refuse it at authoring
time too.

**Every node has a `type`, and `type` is an open string in the schema while the
Elixir registry refuses a type it does not know.** Those are the two halves of
one rule. The schema does not enumerate types, because a schema that did would
have to be revised in `riddler_spec` before a type could be added here, and
because a host that carries a document through a pipe should not have it
rejected by a validator older than the type. The registry does enumerate them,
so an unknown `type` is an admit finding naming the type and the node, never a
node silently passed through.

**Every node has a `key`.** It matches `[a-z][a-z0-9_]*`. Every key in a
document - a screen's or a node's - is unique across the whole document, not
merely within its screen. The key is how a diagnostic names a node, how a
response is addressed, and how a host correlates a resolved node with the node it
was authored from; a vocabulary that gives keys only to the nodes it thinks need
them has already lost the ability to say which node a finding is about.

**A node may carry a `condition`, and a condition is a `predicator` expression
over `context.*` and `responses.*`.** Three cases, and they are different
things. A condition that does not parse is an admit finding: it is wrong about
the document, and the author should be told before a visitor arrives. A
condition that parses but cannot be evaluated at resolve time - a variable the
context does not carry - hides the node and reports it in the resolved document's
diagnostics. A condition that evaluates false hides the node silently, because
that is not an error, it is the condition doing its job.

**The node vocabulary, `responses`, buttons, `outcome` and `writes` are the
screens kind's and no other's.** They exist because a screen is shown to a
visitor who fills it in and presses something; a kind with no visitor and no
submission carries none of them, and a kind that wants one of them says so in
its own record rather than inheriting it from this one. What is shared across
kinds is the template subset, conditions, containers, diagnostics and findings,
and those rules are written below for screens and generalised by the
forthcoming ADR-0004.

**The v1 types are `heading`, `text`, `text_question`, `button` and `variant`.**
Their fields are:

`heading` carries `level`, an integer from 1 to 6, and `text`.

`text` carries `text`.

`text_question` carries `label`; and optionally `placeholder`, `required` (a
boolean, default false) and `format` (a string naming a validation format the
package knows; `email` is the one the fixture uses). `answer_options` is the
field name reserved for the select question types - a choice question, a multi-select -
and those types are not built in this version. Naming the field now is what keeps
a later select question from arriving under a second spelling.

`button` carries `label` and `outcome`; `outcome` is required. It may carry
`writes`, a map whose keys are `responses.<path>` and whose values are the
two-element form `["const", value]`. It may carry `style`, a string from an open
set the renderer owns, with `primary` and `secondary` named here so that a host
has something to render and an editor has something to offer; a style this
package does not recognize is passed through, not refused, because presentation
is not this package's to enumerate. And it may carry `validates`, a boolean
defaulting to true: a button that submits a screen validates that screen's
responses first, and the opt-out is what lets a Back button leave a half-filled
screen without an error.

`variant` carries `nodes`, a list of candidate nodes. First match wins: the
candidates are considered in order and the first whose condition holds is the
winner. A candidate with no condition is unconditional and wins if it is reached,
so the last candidate with no condition is the default; a candidate with no
condition that is not last makes every candidate after it dead. The winner
replaces the container in the resolved output, so a host that can render a
document can render a resolved one and nothing downstream needs to know a
container was ever there. A `variant` with no candidates is an admit finding.

**`text`, `label` and `placeholder` are templates in the ADR-0003 subset.**
They are compiled by the same code an editor calls, so a template this
package refuses is refused at admit time, with the node's key on the finding.
Any other string field in a document is literal text.

**The host-supplied root is `context` and what a visitor submits is
`responses`.** A response is addressed `responses.<key>`, where the key is the
key of the question node it belongs to; that is the whole of the correspondence, and
there is no second naming scheme for a field. Both roots are readable by a
condition and by a template.

**The vocabulary is fixed here for every document, case and schema downstream.**
The field a button carries is `outcome`; a document that spells it `action` is
refused. The field that records what a control sets is `writes`; a document that
spells it `payload` is refused. The root a visitor's submissions live under is
`responses`; a document that spells it `answers` is refused. These are refusals,
not renames: nothing is accepted and rewritten, because a document that is
accepted under two spellings will be authored under both.

**A resolved screen is the same shape as the screen it came from.** Same
envelope, same screen `key` and `title`, nodes in the same order, with four
differences and one addition. No node carries a `condition`: every condition has
already been decided, and a node that is present is a node that is shown.
Hidden nodes are absent rather than flagged. Variants are collapsed to their
winner. Every template field has been rendered to text. `writes` is carried
through unchanged, because it is what the host applies when the visitor presses
the button and is not this package's to resolve.

**A resolved document carries `diagnostics`.** It has `missing_variables`, a
list naming each template variable that was absent together with the key of the
node whose template wanted it, and `undecidable_conditions`, a list naming each
node key whose condition could not be evaluated. A resolved document with a
non-empty `diagnostics` is still a resolved document: resolution reports, it does
not refuse. Refusal is admit's job.

**Enumeration is delegated to the code half's tests.** The exact finding
messages, the full list of validation formats, and the field-by-field admission
rules are `Riddler.Screens.Document`'s tests and the corpus emitted from them.
This record asserts what the categories are; a list in prose and a list in code
drift apart, and only one of them runs.

## Consequences

Three code halves follow, each with the enumerating tests this record delegates
to. One builds `Riddler.Screens.Document.admit/1` and `validate/1` with the type
registry, and is held to admitting the fixture named in the Context with zero
findings. One builds `Riddler.Screens.resolve/2`, which produces the resolved
document described above, diagnostics included. One builds
Riddler.Screens.validate_responses/3 and its arity-4 form, which is where
`required` and `format` are enforced and where a button's `validates` is
consulted.

The first release of this package named those modules `Riddler.Elements`, after
the nodes inside a screen rather than after the kind they belong to. The code
half renames the tree to `Riddler.Screens` and the corpus capabilities from
`elements.*` to `screens.*` with 0.1.0, and adds the `kind` envelope field and
its `document.unknown_kind` finding at the same time; no `Riddler.Elements`
name and no `elements.*` capability survives that release.

The shared rules this record states - key uniqueness, conditions, the variant
container, diagnostics and findings - are written here for screens because
screens is the only kind v1 ships. They are generalised to every kind by
ADR-0004, the shared content machinery, which is forthcoming and precedes the
first non-screen kind's record. Until then a reader looking for a shared rule
reads this record, and that is the reason ADR-0004 exists.

The JSON Schema for this document is written from this record, in the draft the
corpus test validates against, and lives beside the corpus. It enumerates the
envelope, the screen and the common node fields, and leaves `type` an open
string, exactly as the rule above says: the registry, not the schema, is what
refuses an unknown type.

Renderers own `style` and own everything else about presentation. This package
neither validates a style value nor ships a default for one.

Nothing here decides transport, authentication, streaming, the identity or
durability of a visitor's execution, or the editor; ADR-0001 left those open and
this record leaves them open. Nothing here decides the select question types: the field
name is reserved, the behavior is not.

## Typespecs

Minimal, and a contract for the code half rather than a second source of truth.

```elixir
@type document :: %{
        schema_version: pos_integer(),
        kind: String.t(),
        id: String.t(),
        metadata: %{optional(String.t()) => term()},
        screens: [screen()]
      }

@type screen :: %{key: String.t(), title: String.t(), nodes: [node_t()]}

@type node_t :: %{
        :type => String.t(),
        :key => String.t(),
        optional(:condition) => String.t(),
        optional(atom()) => term()
      }

@type resolved :: %{
        schema_version: pos_integer(),
        kind: String.t(),
        id: String.t(),
        metadata: %{optional(String.t()) => term()},
        screens: [screen()],
        diagnostics: diagnostics()
      }

@type diagnostics :: %{
        missing_variables: [%{key: String.t(), variable: String.t()}],
        undecidable_conditions: [%{key: String.t(), condition: String.t()}]
      }
```

## Worked examples

One per type. The two domains are the signup wizard the fixture authors and a
multi-tenant host application that processes credit-card payments.

`heading`, from the signup wizard:

```json
{ "type": "heading", "key": "account_heading", "level": 1, "text": "Create your account" }
```

`text`, from the payments host - a template field, rendered before the visitor
sees it:

```json
{
  "type": "text",
  "key": "card_intro",
  "text": "Charging {{ context.tenant_name }} for {{ responses.seats }} seats."
}
```

`text_question`, from the payments host, with a format and a condition:

```json
{
  "type": "text_question",
  "key": "billing_email",
  "condition": "context.send_receipts == true",
  "label": "Where should the receipt go?",
  "placeholder": "billing@example.com",
  "required": true,
  "format": "email"
}
```

`button`, from the signup wizard, writing a response and naming what it raises:

```json
{
  "type": "button",
  "key": "plan_business",
  "condition": "responses.seats > 1",
  "label": "Take the business plan",
  "outcome": "business_chosen",
  "writes": { "responses.plan": ["const", "business"] },
  "style": "primary"
}
```

A Back button on the same screen is where `validates` earns its place:

```json
{
  "type": "button",
  "key": "plan_back",
  "label": "Back",
  "outcome": "went_back",
  "validates": false
}
```

`variant`, from the payments host - the first candidate whose condition holds
wins, and the last candidate carries no condition, so it is the default:

```json
{
  "type": "variant",
  "key": "card_notice",
  "nodes": [
    {
      "type": "text",
      "key": "card_notice_declined",
      "condition": "context.last_charge_status == 'declined'",
      "text": "The card on file was declined. Try another one."
    },
    {
      "type": "text",
      "key": "card_notice_expiring",
      "condition": "context.card_expires_within_days < 30",
      "text": "The card on file expires soon."
    },
    {
      "type": "text",
      "key": "card_notice_default",
      "text": "We will charge the card on file."
    }
  ]
}
```

A resolved screen. Take the signup wizard's plan screen, resolved against a
context and a set of responses in which `responses.seats` is `3` and
`responses.first_name` is `Ada`. The conditional hint is shown, the personal-plan
button is hidden because its condition is false, and the business-plan button and
the Back button are shown; every template has been rendered and no condition
survives:

```json
{
  "schema_version": 1,
  "kind": "screens",
  "id": "edoc_signup_screens",
  "metadata": { "name": "Signup screens", "description": "...", "domain": "signup" },
  "screens": [
    {
      "key": "plan",
      "title": "Pick a plan",
      "nodes": [
        { "type": "heading", "key": "plan_heading", "level": 1, "text": "Pick a plan" },
        {
          "type": "text",
          "key": "plan_intro",
          "text": "You can change this later. Nothing is charged today."
        },
        {
          "type": "text_question",
          "key": "seats",
          "label": "How many seats?",
          "placeholder": "1",
          "required": false
        },
        {
          "type": "text",
          "key": "plan_business_hint",
          "text": "More than one seat puts you on the business plan, Ada."
        },
        {
          "type": "button",
          "key": "plan_business",
          "label": "Take the business plan",
          "outcome": "business_chosen",
          "writes": { "responses.plan": ["const", "business"] }
        },
        { "type": "button", "key": "plan_back", "label": "Back", "outcome": "went_back" }
      ]
    }
  ],
  "diagnostics": { "missing_variables": [], "undecidable_conditions": [] }
}
```

---

Recorded 2026-09-14, bead rd-n0j. Rewritten in place while
still proposed on 2026-09-15, bead rd-9wd: the record is now
the screens kind's document, the envelope carries an optional `kind`, and the
rules that are screen-only are named as such.

Accepted 2026-09-15, bead rd-5c3, after a claim-by-claim
reading against `main` at `b790db1` (riddler 0.1.0, published). The code halves
that built what this record decides: `Riddler.Screens.Document.admit/1`,
`validate/1` and the type registry (PR 6), `resolve/2` and `resolve_screen/3`
(PR 7), and `validate_responses/3` and `/4` (PR 8), with the corpus and its
`screens.*` capabilities (PR 9) and the rename and the `kind` envelope field
(PR 15). The paragraph above, recording a rewrite made before this record was
accepted, describes the state this Note ends: the record is accepted from this
date, and a further change to what it decides is an amendment, not an edit in
place.

Four places where this record and the code it describes do not yet line up are
carried as notes by addition rather than as corrections, each with a bead:
the envelope shapes this record states - `schema_version` an integer, `id` a
string, `required` and `validates` booleans, `style` a string - are stated here
and not yet checked by `validate/1`, which is a gap in the code and not in this
record (rd-xxb); the code raises a finding for an unreachable variant candidate,
which this record describes as dead weight without saying it is refused
(rd-d8e); `resolve_screen/3` returns a screen without the diagnostics its
resolution produced, which this record does not decide either way (rd-439); and
`metadata`'s `name`, `description` and `domain` are named here as what the block
carries without a requiredness rule, and none is required in the code (rd-xvv).

## Amendment, 2026-09-17: the screen validated is the screen shown

Status: accepted (2026-09-18)

This record decided what a screen document is, what a resolved screen is, and
that a set of responses is checked against the resolved screen and nothing
else. That last rule is right. What v1 shipped got it wrong in one place, and
this amendment changes what the record decides there.

### What the record now decides

**Validation resolves the screen against the same root the host resolved
with.** A check on a visitor's responses takes the `context` and the
`responses` the host had in hand when it showed the screen, resolves that
screen against them, and checks what comes back. The empty `context` is not
the contract. A screen resolved for validation and the screen the visitor was
actually shown are the same screen, and a rule stated about one holds of the
other.

The principle this record already carries - that a node a condition hid is a
node the visitor never saw and cannot be held to - is unchanged and is the
reason for the amendment rather than a casualty of it. Hiding is decided by
the host's root, because that is the root the visitor was shown through.

### What v1 did, and why it was wrong

Riddler.Screens.validate_responses/3 and `/4` built their own root out of
the responses they were handed and an empty `context`
(`lib/riddler/screens.ex`, in the arity-4 body, read at
`e7d76bf07f43e1ff0473d511857e42ff2b770b3e`). The module documentation stated
that as the intent: a screen whose question is conditional on `context` was
said to resolve the way it would for a visitor the host knows nothing about.

The consequence is a false pass, and it is reproducible. Take a screen with
two required text questions: `full_name`, unconditional, and `vat_id`, carrying
the condition `context.is_business == true`. A host resolves that screen under
the root `%{"context" => %{"is_business" => true}, "responses" => %{}}`. Both
questions come back, with clean diagnostics, and the visitor is shown both. The
visitor fills in `full_name`, leaves `vat_id` blank, and submits. Validation
answers `:ok`.

It answers `:ok` because validation did not resolve the screen the visitor saw.
It resolved a different screen, against a root whose `context` is empty, on
which `context.is_business == true` cannot be decided; an undecidable condition
resolves to hidden; and a hidden question cannot fail. The same blank on
`full_name`, which no condition guards, answers
`{:error, [%Riddler.Finding{code: "response.required"}]}` - so the check works,
and only the conditional question slips through it.

The signal that something was wrong was already being produced and thrown away.
Resolving against that internally built root yields
`undecidable_conditions: [%{key: "vat_id", condition: "context.is_business == true"}]`.
`resolve_screen/3` discards the diagnostics it computes into an
underscore-bound tuple element, so validation never sees them. The node was
hidden from the validator, not from the visitor, and nothing on the return
distinguished those two cases.

This was not a gap in the rules this record states. It was a defect, in that
the code did not resolve against the root the record's own reasoning assumes,
and a defect in this record too, in that it did not say which root validation
resolves against and so left the empty one defensible. This amendment says it.

### The surface

The function is named `validate_screen`, and it takes the same root that
`resolve/2` and `resolve_screen/3` take:

    validate_screen(document, screen_key, root, pressed_button_key \\ nil)

`root` carries `context` and `responses`, exactly as it does everywhere else in
this package. The responses being checked are the ones inside that root; there
is no second place to put them.

**`validate_responses/3` and `/4` are removed, not deprecated.** Two reasons,
and the first is the weaker one. A new positional argument cannot be added to
the existing name: `validate_responses/4` already takes a bare guarded `map()`
in the third position, so a root map added as a fourth positional would be
indistinguishable from the pressed button key at the call site, and a root map
added as a third would be indistinguishable from the responses map. The arity
is taken. That forces a new name; it does not by itself force the old name out.

What forces the old name out is that a lenient twin of a sound function invites
exactly the mistake this amendment fixes. `validate_responses/3` is the shorter
call, the one already in the documentation, and the one a host reaches for when
it has responses and has not thought about the root. Keeping it alive under a
deprecation notice keeps the false pass available to every caller who does not
read the notice, and the failure mode is silent: a required question is not
asked about, and the submission is accepted. A deprecation warning is the wrong
instrument for a check that wrongly answers `:ok`. This package is at 0.1.0 and
a breaking change before 1.0 is the cheap moment to make it, so the removal is
the whole change and there is no transitional surface.

This is a breaking change to a public function of 0.1.0. It ships in the next
release cut after it lands.

### An undecidable condition is a finding

When the screen resolved for validation carries a condition that cannot be
decided against the root it was given, validation answers a finding rather than
`:ok`. It does not answer `:ok` by treating the node as hidden, and it does not
answer `:ok` by treating the node as shown.

This follows from the amendment above rather than standing beside it. Once
validation resolves against the host's real root, an undecidable condition
means the root the host handed in does not carry what the document asks about -
which is a defect in the call, not a property of the visitor. Answering `:ok`
would return the package to the behaviour this amendment removes, in a narrower
case. The diagnostic already exists at the point it is currently discarded; the
change is to surface it rather than to compute it.

The code half is a separate bead (`rd-4a2` for the surface, and the finding
itself behind it); this record decides that the behaviour is a finding and
leaves the finding's code to the bead that raises it. This record does not
introduce a finding-code registry: `Riddler.Finding` carries a `code` string and
no enumeration, and nothing here changes that.

### A single-screen call returns its diagnostics

This record's foot note carried an open question: whether `resolve_screen/3`
returns the screen's diagnostics beside the screen, which the record did not
decide either way (`rd-439`). The question can no longer be deferred, because
the validation surface this amendment decides is itself a single-screen call
that now has diagnostics it must either return or drop, and dropping them is
what produced the defect above.

**It returns them.** A single-screen call answers with the screen and the
diagnostics its resolution produced, so a caller is never handed a screen whose
resolution reported something without being handed the report. `resolve_screen/3`
answers `{:ok, screen, diagnostics}`, with `diagnostics` the same shape
`resolve/2` already carries on its resolved document: `missing_variables` and
`undecidable_conditions`.

**This is a second breaking change in the same release, and it is recorded here
so that it is not discovered as a surprise.** `resolve_screen/3` is public, is
documented with executable examples that match on `{:ok, screen}`, is cited by
ADR-0001 as the call that resolves one named screen, and is called inside this
package by the corpus runner. Every one of those changes with the return. The
alternative - leaving `resolve_screen/3` alone and giving only the new
validation call its diagnostics - was rejected because it leaves two
single-screen calls in one module disagreeing about whether a caller is told
what resolution found, and that disagreement is the shape of the defect this
amendment exists to close.

### What is unchanged

The document, the node vocabulary, the resolved shape, the `writes` and
`outcome` fields, the lenient template rendering, the `missing_variables` and
`undecidable_conditions` diagnostics and what goes in them, and the rule that
checks run over the resolved screen and nothing else. `resolve/2` keeps its
arity and its return. Earlier prose in this record and in ADR-0001 that names
`validate_responses` describes what v1 did and stays as the historical record
of it.

---

Noted 2026-09-17, beads rd-gwn, rd-d8e, rd-xvv and rd-xva.
Four notes by addition, each read against `main` at `7a2dd8f`. They record
what this record was silent on; none of them changes what it decides, and
none of them bears on the amendment above.

**A decoded document reaches the runtime atom-keyed, except `metadata`.** The
Typespecs section above writes `metadata` as `%{optional(String.t()) =>
term()}` while a screen and a node are atom-keyed, and never says which of
those two forms a host's decoded JSON arrives in. Both do, and the boundary
is `admit/1`. What a host hands in is the decoded JSON map, string keys
throughout, as `Jason.decode!/1` gives it; what the rest of the package reads
is the struct `admit/1` builds (`lib/riddler/screens/document.ex`, `admit/1`,
read at `7a2dd8f`). In that struct the envelope fields, every screen
(`%{key: ..., title: ..., nodes: [...]}`) and every node are atom-keyed, and
`metadata` alone is carried through with its string keys exactly as written.
The reason for the exception is the envelope rule above that `metadata` is an
open map: a host may put what it likes beside `name`, `description` and
`domain`, so its keys are not drawn from any vocabulary this package knows,
and string keys are the only form that can hold them without this package
turning host input into atoms. The typespec is right as it stands; this note
says which side of `admit/1` each form lives on. The same reasoning is why no
unrecognized node field becomes an atom either: `admit/1` copies a field onto
a node only when that field's own name, as a string, is a key of the raw
node, so every atom in an admitted node comes from this package's vocabulary
and none from the document.

**An unconditional variant candidate that is not last is an admit finding.**
The variant rule above says such a candidate makes every candidate after it
dead and stops there, while the empty variant beside it is explicitly a
finding. This note decides that the unreachable case is one too, on the
reasoning the Context already gives: the loss is silent, and a vocabulary
that can lose part of a document without saying so is what this record is
written against. The code is `document.unreachable_variant_candidate`, one
finding per unconditional candidate that is not last, carrying the variant's
own key as the node key and `nodes` as the field, with the buried candidate
named in the message - the variant is the node the author has to fix. It is
raised by Riddler.Screens.Type.Variant.validate/1
(`lib/riddler/screens/type/variant.ex`, the private `unreachable/2`, read at
`7a2dd8f`), listed with the other codes in `Riddler.Screens.Document`'s
moduledoc (`lib/riddler/screens/document.ex`, read at `7a2dd8f`), and pinned
by a test and by the corpus case "An unconditional candidate that is not last
is refused, because it buries every candidate after it"
(`corpus/screens/admit.json`). The record and the code already agreed on the
behaviour; what this note closes is that the record did not say it.

**None of `metadata`'s `name`, `description` and `domain` is required.** The
envelope rule above names the three as what the block carries and types them
as strings without stating a requiredness rule, which leaves a reader free to
read the naming as a requirement. It is not one. A document with no
`metadata` at all is admitted, and so is one whose `metadata` carries none of
the three: `admit/1` takes the block whole when it is a map and substitutes
the empty map when it is absent (`lib/riddler/screens/document.ex`,
`admit_metadata/1`, read at `7a2dd8f`), and `validate/1` raises no finding
about `metadata`, having no check over the block at all. The three names are
a convention this record offers so that hosts and editors spell one idea one
way, not a schema this package enforces; a host that needs one of them
present enforces that itself. This note decides the open reading rather than
merely reporting the code: requiring any of the three would be a new refusal
of documents 0.1.0 admits, and the reason this record gives for naming them -
so that an editor has something to offer - is served without one.

**A node field this version does not know is dropped at admit, with no
finding.** This record enumerates each type's fields and is silent on what
becomes of a field outside that enumeration on a node whose `type` is known.
It is dropped: `admit/1` copies the common fields and the fields the type's
own `fields/0` names, and nothing else reaches the admitted node
(`lib/riddler/screens/document.ex`, `admit_typed/3` and the private `take/2`,
read at `7a2dd8f`); `validate/1` raises nothing about it. That is the narrow
counterpart of the loud refusal of an unknown `type` rather than an exception
to it: an unknown type means this package cannot say what the node is, while
an unknown field on a known type is a field this package can say is no part
of the type. Dropping it rather than carrying it is also what keeps host
input out of the atom table. `metadata` is the declared place for what a host
wants to keep beside the vocabulary. Whether such a field should in addition
raise a finding is left open here exactly as it was before this note: naming
a code for it would change what this record decides, and that is an
amendment's work, not a note's.

`answer_options` is that rule's likeliest case, and this note names it. While
the select question types are unbuilt, a document carrying `answer_options` on
a `text_question` is admitted and the field is dropped, with no finding: the
reservation above reserves the spelling, not a behaviour. A host authoring
choices before those types exist is authoring something this version will not
show and will not mention.

The same enumeration under-names `text_question` in one further way, which
this note closes. That type also admits `pattern`, `min` and `max`
(`lib/riddler/screens/type/text_question.ex`, `fields/0`, read at `7a2dd8f`).
They are parameters of the validation formats the rule above delegates to -
`pattern` is the expression the `pattern` format holds a response to, and
`min` and `max` are the bounds the `integer` and `number` formats hold one
between - and each is read only by the format that owns it, so a question
declaring one without the format that reads it declares something nothing
consults.

---

Noted 2026-09-17, bead rd-xxb. One note by addition, read
against `main` at `342c790`. It records the codes that check the envelope and
boolean shapes this record already states; it changes nothing this record
decides, and it does not bear on the amendment above.

**The envelope and boolean shapes this record states are checked, one code
each, and only where the document carries the field.** The Decision above
types `schema_version` as an integer and `1` in this version, `id` as a string
that names the document, a screen's `title` as a string, `required` and
`validates` as booleans, and `style` as a string from an open set the renderer
owns; the Typespecs section writes the first three as `pos_integer()` and
`String.t()`. v1 carried every one of them from the decoded JSON onto the
admitted struct without reading it, so a document declaring a `schema_version`
of 2, an `id` of 7 or a screen titled with a number validated clean. It no
longer does. The codes are `document.invalid_schema_version` for a
`schema_version` that is not the one this package implements,
`document.invalid_id` for an `id` that is not a string,
`document.invalid_title` for a screen `title` that is not a string,
`document.invalid_required` for a question's `required` that is not a boolean,
`document.invalid_validates` for a button's `validates` that is not a boolean,
and `document.invalid_style` for a button's `style` that is not a string. The
first two carry the field and no node key, because the envelope is the
document's and not any one node's; `document.invalid_title` carries the
screen's key, because the screen is what the author has to fix; the other
three carry the node's key. Each check is added by this bead's own commit, so
none of them is citable at the `342c790` this note was read against: the
envelope and title checks are `Riddler.Screens.Document`'s (the private
`envelope_findings/1` and `title_findings/1` in
`lib/riddler/screens/document.ex`), and the three field checks belong to the
types that name the fields (the private `required_findings/1` in
`lib/riddler/screens/type/text_question.ex`, and the private
`validates_findings/1` and `style_findings/1` in
`lib/riddler/screens/type/button.ex`). That is the same division that already
puts a heading's level range in the heading and a format's name in the
question (`lib/riddler/screens/type/heading.ex`, `validate/1`, and
`lib/riddler/screens/type/text_question.ex`, the `format` branch of
`validate/1`, both read at `342c790`).

**Three passages state the schema version, and the check took the narrowest
of them.** The Decision above says `schema_version` is "an integer, `1` in
this version"; the Typespecs section writes `pos_integer()`; and the gap Note
above, in the sentence that names this bead, lists "the envelope shapes this
record states - `schema_version` an integer, `id` a string, `required` and
`validates` booleans, `style` a string - are stated here and not yet checked
by `validate/1`". Two of those three say only that it is an integer.
`document.invalid_schema_version` implements the narrowest reading: an integer
other than 1 carries the finding. **The implementation therefore went
narrower than the sentence that commissioned it**, and this note records that
rather than leaving a reader to discover it from the code. The Decision is
what governs where the three differ, on the Typespecs section's own terms - it
opens by calling itself "Minimal, and a contract for the code half rather than
a second source of truth" - and the gap Note's list is a summary of what was
unchecked rather than a fourth statement of the contract. A version that is
the runtime for a second schema version widens the check by amending the
Decision, which is the passage that decides. That same list names five of the
six shapes checked here; a screen's `title` is the sixth, and it comes from
the screen rule in the Decision and from the `screen` type in the Typespecs
rather than from that list.

The schema is the fourth reading and it is wider still: it types
`schema_version` as `integer` with no `const`
(`priv/schemas/element-document.schema.json`, read at `342c790`), so a
document declaring 2 is schema-valid and carries a finding here. That is not a
disagreement between the schema and the runtime but the thing the schema's own
description already says, that a validator holding it and a runtime admitting
the same value agree because schema-valid means **admitted** - not that an
admitted document is free of findings. `kind` is the standing precedent: an
open string in the schema, enumerated by the runtime, and a kind no runtime
knows is schema-valid and a finding.

**Each is a shape check and none of them is a requiredness check.** A field
this record types but the document omits raises nothing: the schema requires
`screens` of a document and `nodes` of a screen and nothing else
(`priv/schemas/element-document.schema.json`, read at `342c790`), so a
document with no `schema_version`, no `id` or no screen `title` is a document
this version admits and validates clean, exactly as before. That is the same
reading the note above takes for `metadata`'s three names, and for the same
reason: requiring a field this record names would be a new refusal of
documents 0.1.0 admits, which is an amendment's work and not a note's; the
question is carried as rd-5v2. One
consequence is worth stating, because the struct cannot see it and because it
is not symmetrical across the six. On the envelope and on the screen an
omitted field and a field written as JSON `null` both reach the runtime as
`nil`, so a `null` `schema_version`, `id` or `title` reads as an absent one
and raises nothing, while the schema above types each of the three and refuses
the null. The three node fields answer the other way: `required`, `validates`
and `style` are read with `Map.fetch/2` from a node that carries only the
fields it declared, so an explicit `null` arrives as a value that is present
and is neither a boolean nor a string, and each raises its own finding. The
same `null` is therefore refused on three of the six fields and accepted on
the other three in one call - probed on all six rather than reasoned about.
Which of the two answers should hold for all of them is carried as rd-6kl and
is not settled here, because making them agree either adds a refusal or
removes one. A host that wants a field present enforces that itself, or holds
the document to the schema.

**`style` is checked for being a string and for nothing more.** The rule above
that a style this package does not recognize is passed through rather than
refused is unchanged: `primary` and `secondary` are named there so that a host
has something to render, and any other name reaches the renderer untouched.
What the check adds is that the name is a name - a renderer handed a number
has nothing to look up - and it is the narrow counterpart of the open set
rather than an exception to it.

The Consequences section above has to be read with this note beside it. It
says that renderers own `style` and that "this package neither validates a
style value nor ships a default for one", and from this note's date that
sentence is true of only half of the distinction drawn here: **which** style a
value names is still never validated - no name is refused, no default is
supplied, and `primary` and `secondary` stay offers rather than an enumeration
- while **that** the value is a name at all now is. A reader arriving at that
sentence should read "validates a style value" as "judges which style it is",
which is what it was written to promise and what the check leaves untouched.
The gap Note above already authorizes the check, by listing `style` a string
among the shapes this record states and the code did not check and naming this
bead for it; what it did not do, and what this paragraph does, is say that the
Consequences sentence reads the other way.

**Nothing in the conformance corpus changes.** Every case in the three
screens capability files was enumerated field by field - 71 of them, 70 with
an object for a document and one whose input is not an object at all. All 70
declare `schema_version` 1 and a string `id`, every screen title in them is a
string, and not one `required`, `validates` or `style` in them is off-shape,
so no case's stated answer moves and the case counts are untouched. The corpus gains no case here. The shapes are pinned by the suite
instead, by seven tests this bead's commit adds to
`test/riddler/screens/document_test.exs`: one per shape, each red before the
check it names existed, plus one that holds the checks to saying nothing about
a field the document omits.

---

## Amendment, 2026-09-17: an uncompilable pattern is the document's defect

Status: accepted (2026-09-18)

This record decided which string fields of a document this package compiles,
and it decided that a validation format's own check belongs to response
validation. A `pattern` sits between those two rules, and v1 read it as
entirely the second one's. This amendment changes what the record decides
about one half of it.

### What the record now decides

**A `pattern` a question declares for the `pattern` format is an expression
the document is held to being compilable, and one that is not is refused at
admit, as `document.invalid_pattern` carrying the field `pattern` and the
node's key.** Refused at admit means an admit-time finding and not a refusal
to admit: `admit/1` is unchanged, a document carrying such a pattern is still
a document, and the finding comes from `validate/1`. That is what this record
means by an admit finding throughout, and it is what the schema says of
itself - everything a document can be wrong about "is a finding a runtime
raises against an admitted document, not a reason the value is not a
document", so that schema-valid means admitted
(`priv/schemas/element-document.schema.json`, read at `27f9d91`).

**Response validation no longer reports that case.** A defect reported from
two layers is worse than one reported late, and the response was never what
was wrong: nothing a visitor could type satisfies an expression that does not
compile.

**The check follows the format, not the field.** It raises only where the
question declares `format` as `pattern`. A `pattern` on a question that asks
for another format, or for none, stays exactly what the note above already
says it is - a field nothing consults - and carries no finding at either
layer. This amendment deliberately decides the narrower thing: it moves
which layer refuses an expression the `pattern` format cannot use, and it
does not widen which patterns are looked at.

**The shape check is part of it, and is named here rather than left to the
code.** A `pattern` that is not a string at all - a number, a boolean, or a
JSON `null`, which reaches an admitted node as `nil` - is not an expression
either, and it carries the same code and the same field. One code covers both
because they are one defect from the document's side: the question declares
something nothing can compile. This is the same kind of shape check the note
above names one code each for, and it is stated in the same way, so that a
reader learns it from the record rather than from a clause of the
implementation.

**One case stays with response validation.** A question that declares
`format` as `pattern` and declares no `pattern` at all. There is no
expression for the document check to read, so it raises nothing, and response
validation answers `response.format` with the field `pattern` - a response
cannot be in a form the question never states. Whether a format declared
without the parameter it reads should itself be a document finding is a
question this amendment does not decide.

### Why an amendment and not a note

Because this reverses the layer the Decision assigns, and because it refuses
documents this version admitted. Three passages have to be read to see that,
and the first attempt at this change rested on two of them misread; they are
set out plainly here so that the next reader does not have to rediscover it.

**The record does not say a `pattern` is a regular expression.** The phrase
appears nowhere in what this record decided, nor in any note on it; once this
amendment lands it occurs in the record exactly once, in the sentence you are
reading, which is a report of the phrase and not a use of it. What the record
says is that "`pattern` is the expression the `pattern` format holds a
response to", that `pattern`, `min` and `max` "are
parameters of the validation formats the rule above delegates to", and that
"each is read only by the format that owns it, so a question declaring one
without the format that reads it declares something nothing consults" (the
note above, read at `27f9d91`). Every clause of that places the field on the
**format's** side and says nothing about this package compiling anything at
admit. The regular-expression wording is the code's, and at the SHA cited
above it is in two places rather than one: the moduledoc of
`Riddler.Screens.Type.TextQuestion`, and - the more telling of the two - the
text of the finding response validation raised, which is what a host's caller
actually read (`lib/riddler/screens/validation.ex`, the private
`pattern_finding/1`, read at `27f9d91`). Neither is this record deciding
anything: a sentence in a moduledoc and a sentence in a runtime message are
both the code describing itself, and the second is the code describing itself
to a visitor's host. That second occurrence is gone as this bead leaves the
tree - the same commit reworded that message, because after the move it only
ever answers a question declaring no pattern at all - so a reader looking for
it reads it at the SHA cited here rather than on the current default branch.

**The templates rule does not extend to it, and its next sentence says so.**
That rule reads in full, word for word, with the record's own bold on the
first sentence and the bold on the last sentence mine: "**`text`, `label` and
`placeholder` are templates in the ADR-0003 subset.** They are compiled by the
same code an editor calls, so a template this package refuses is refused at
admit time, with the node's key on the finding. **Any other string field in a
document is literal text.**" The record emphasises the rule; the emphasis
added here is on its limit, which is the clause the first attempt at this
change quoted around. A
`pattern` is another string field. Read whole, that passage does not license
treating a `pattern` as compiled-at-admit - it classes it as literal text as
far as the document is concerned, which is the opposite. So this amendment
does not extend an existing rule by analogy. It carves a third kind of string
out of that sentence: not a template, not literal text, but an expression one
format compiles, which the document is held to having written compilably. The
templates rule stands unchanged for the three fields it names, and "any other
string field is literal text" now has this one stated exception.

**And the Consequences section assigns the other side to response
validation:** it commissions the half that builds
Riddler.Screens.validate_responses/3 "and its arity-4 form, which is where
`required` and `format` are enforced". The compilability of a `pattern` was
part of enforcing `format` there, and this amendment takes it out. v1
implemented exactly what that sentence said: a question whose `pattern` was
`[0-9` validated clean as a document and answered `response.format` with the
field `pattern` against whatever the visitor typed
(`lib/riddler/screens/validation.ex`, the private `pattern/2` and
`pattern_finding/1`, read at `27f9d91`).

**The test the record sets for itself is met.** The note above, deciding a
narrower question, states it: requiring a field this record names "would be a
new refusal of documents 0.1.0 admits", and naming a code for a question this
record leaves open "would change what this record decides, and that is an
amendment's work, not a note's". A document whose pattern does not compile
validated clean in 0.1.0 and now carries a finding. That is a new refusal of
a document this version admitted, and it changes which layer the record
assigns a check to. It is an amendment's work on both counts, and it lands at
proposed.

### What is unchanged

A compilable `pattern` is enforced at response validation exactly as before,
against the whole response, anchored at both ends. `admit/1` refuses nothing
new. No other format's parameters are read at admit: `min` and `max` are
untouched, and a question declaring them without the formats that read them
still declares something nothing consults. The fixture this record is held to
still admits and validates with zero findings. Nothing about
`resolve/2`, the resolved document, or the diagnostics it carries is touched.

### Consequences

The check is `text_question`'s, beside the `format` and `required` checks and
for the reason the note above gives for that division - the type that names
the field owns the check on it. It compiles through the same function the
format compiles through rather than carrying a second copy of the anchors,
because a document check holding an expression to anchors the format did not
apply would admit a pattern the format cannot use, or refuse one it can, which
is this defect reintroduced from the other end. That function is in
Riddler.Screens.Validation, which is `@moduledoc false` and no part of this
package's surface, as its own documentation says. Both are added by this
bead's own commit and so are citable at no earlier SHA.

**One conformance case changes side, and the corpus gains none.** The response
validation corpus stated `ok: false` with a `response.format` finding for a
checkout document whose `card_last_four` pattern was `[0-9`. That capability
now answers `ok: true` for it, so the case states that and its name says why.
No case is added and no case count moves. A case stating
`document.invalid_pattern` against the admit capability would pin the other
half of this boundary and is left for the corpus pass.

---

Noted 2026-09-17, bead rd-mnp. One note by addition, read
against `main` at `4208433`. It re-labels three of this record's own citations
because the change that carries this note renames the file they cite; it
records nothing new about the document, changes nothing this record
decides, and changes nothing either amendment above decides.

**The document schema is cited three times above under the name it no longer
carries, and each citation is still sound.** The file those three cite was
named `priv/schemas/element-document.schema.json`, and the change that carries
this note renames it to `priv/schemas/screen-document.schema.json`. The rename
is recorded as a rename at full similarity: the schema's content is untouched
by it, so each SHA those citations name still reads exactly what they say it
reads, under the file's earlier name. From this change onward the path to read
it at is `priv/schemas/screen-document.schema.json`. The three, each located by
the passage it sits in rather than by a line:

- In the passage above beginning "The schema is the fourth reading and it is
  wider still", the citation "(`priv/schemas/element-document.schema.json`,
  read at `342c790`)" supports its reading that the schema "types
  `schema_version` as `integer` with no `const`".
- In the passage above headed "**Each is a shape check and none of them is a
  requiredness check.**", the citation
  "(`priv/schemas/element-document.schema.json`, read at `342c790`)" supports
  its reading that "the schema requires `screens` of a document and `nodes` of
  a screen and nothing else".
- In the amendment above titled "an uncompilable pattern is the document's
  defect", under "What the record now decides", the citation
  "(`priv/schemas/element-document.schema.json`, read at `27f9d91`)" supports
  its reading of what "the schema says of itself": the schema's own
  description, which that passage quotes as "is a finding a runtime raises
  against an admitted document, not a reason the value is not a document",
  and the conclusion that passage draws from it in its own words, that
  schema-valid means admitted.

Each reading stands as written. What moves is the path, and only the path: a
reader following any of the three at a tree carrying this note reads the same
schema at `priv/schemas/screen-document.schema.json`, and at `342c790` or
`27f9d91` reads it at the name those SHAs carry.

**Two other references to the earlier name are correct as they stand and are
deliberately untouched**, by both this note and the change that carries it:
this record's own filename, which is how a record is cited and is fixed by its
number, and the row that links to it from the index in `docs/adr/README.md`.
Neither names the schema; both name this record.

---

## Amendment, 2026-09-17: the per-button opt-out covers an undecidable condition

Status: accepted (2026-09-18)

Two amendments sit above this one. Every reference here to "the amendment
above" means the first of them, headed "the screen validated is the screen
shown"; the second, on an uncompilable pattern, is named in full where it is
cited.

The amendment above decides that a condition the root could not decide is a
finding rather than `:ok`. It states that rule without qualification and it
never names the per-button opt-out, so it left open what a press that declares
it does not validate answers for such a screen. This amendment decides that:
the opt-out covers it.

### What the record now decides

**A button declaring `validates` as `false` answers `:ok` for the screen it
submits even when that screen carries a condition the root could not decide.**
The finding the amendment above introduces is raised where the pressed button
validates. A press through a button that says nothing, and a press through a
key naming no button on the resolved screen, both still report it.

**One narrower case is named here rather than claimed away, and this amendment
decides nothing about it.** `validates` is read from the button the pressed
key names on the resolved screen, and a call naming no button passes a pressed
key of `nil`. A button node carrying `validates` as `false` and no `key` at all
therefore answers to that `nil`: a call naming no button is treated as a press
through it, and the screen answers `:ok`. This version admits such a document
and separately reports it as defective, because a button carries a key
(`document.invalid_key`, `lib/riddler/screens/document.ex`, read at
`4208433d6f318acd00870cf2b5929cb2ccd97a69`), so the case arises only for a
document a host has already been told is wrong, and nothing here is the reason
it behaves that way. Whether a keyless button should be able to opt out at all
is left open exactly as this amendment found it.

The Decision above already says what the opt-out is for: a button "may carry
`validates`, a boolean defaulting to true: a button that submits a screen
validates that screen's responses first, and the opt-out is what lets a Back
button leave a half-filled screen without an error." That sentence is about
navigation. A visitor pressing Back is leaving the screen, not submitting it,
and there is nothing yet to be right or wrong about.

### Why the opt-out wins here

The amendment above gives its own reason for the finding, and read closely that
reason is what carves this case out rather than what swallows it. It says:
"Once validation resolves against the host's real root, an undecidable
condition means the root the host handed in does not carry what the document
asks about - which is a defect in the call, not a property of the visitor."

A defect in the call is the host's. A Back press is the visitor's, and it is
their navigation rather than their submission. Holding a visitor at a screen
they are trying to leave, in order to report a mistake in the host's root,
charges the wrong party for it: the visitor cannot fix the root, cannot see the
finding, and has not claimed that anything on the screen is finished. The host
still learns of the defect, from the same finding, the moment a press that does
validate arrives - and from `resolve/2` and `resolve_screen/3`, which report
`undecidable_conditions` in their diagnostics on every call whatever is pressed.
Nothing is hidden by this; one door out of the screen stops being blocked.

The reading the other way is defensible and was implemented first. The
amendment's rule is stated flat; an undecidable condition is not something a
visitor typed their way into; and the sentence that follows the one quoted
above presses the point - "Answering `:ok` would return the package to the
behaviour this amendment removes, in a narrower case." What decides between
the two readings is what that removed behaviour was: a *submission accepted
unchecked*. A non-validating press accepts no submission, so answering `:ok`
to one does not return the package to it. That is the case the amendment's
reasoning does not reach, and the record above neither reached it nor said so.

It did not say so anywhere else either. The amendment above names `validates`
nowhere and the opt-out nowhere. A button reaches it twice and both times as
the `pressed_button_key` argument of the surface it declares - once in the
signature and once in the argument about which positions are taken - which is
an argument's name and not a rule about what pressing one does. Its
"What is unchanged" list - "The document, the node vocabulary, the resolved
shape, the `writes` and `outcome` fields, the lenient template rendering, the
`missing_variables` and `undecidable_conditions` diagnostics and what goes in
them, and the rule that checks run over the resolved screen and nothing else" -
does not name the opt-out among what it preserves. So the question was open in
both directions rather than decided in one, which is the condition this
amendment exists to end.

### Why an amendment and not a note

Because it changes what this record decides, which is the test this record
states for itself. The note above that decides what becomes of a node field
this version does not know declines to decide whether such a field should also
raise a finding, and gives its reason in these words: "naming a code for it
would change what this record decides, and that is an amendment's work, not a
note's." The operative clause is *changes what this record decides*, and this
entry does: the rule stated above answers a call one way, and this entry
answers the same call another.

**Deciding something the record left open is not by itself that test, and this
record refutes the confusion by example.** The `metadata` requiredness note
says of itself "This note decides the open reading rather than merely reporting
the code" - and remains a note. It sits in the same note block as the sentence
just quoted, at the end of the paragraph immediately before it, so a reader
following that citation lands beside it. It can remain a note because its
decided reading takes nothing away, and so changes nothing this record had
decided. Deciding an open question and changing what the record decides come
apart, and it is the second that governs.

The provenance lines the note blocks carry say the same thing from the other
side, each in its own words. The four-note block: they "record what this record
was silent on; none of them changes what it decides, and none of them bears on
the amendment above." The single-note block, of its own note: "it changes
nothing this record decides, and it does not bear on the amendment above."
This entry fails the operative clause in both spellings twice over. It changes
what the record decides, and it bears on the amendment above as directly as an
entry can, being a qualification of one of its rules.

The other test this record uses points the other way and is not the governing
one. The amendment on an uncompilable pattern asks whether a change is "a new
refusal of documents 0.1.0 admits". This is not: it takes nothing away that 0.1.0
allowed, and restores for one press exactly the `:ok` that 0.1.0 always
answered there. That test is a sufficient reason for an amendment, not a
necessary one, and a change can fail it and still be an amendment's work.

Two further reasons, both practical. This qualifies a rule stated by an
amendment that is itself at `proposed`; a note cannot be accepted or rejected
with the text it qualifies, while a second amendment beside the first can be
read and ruled on as one. And what it settles is a behaviour a host writes code
against, not a consequence of a rule already decided - the rule above and this
one give a different answer to the same call.

### What is unchanged

Everything the amendment above lists as unchanged, and the amendment itself
apart from the one qualification stated here: a validating press still answers
the finding, `missing_variables` still becomes no finding, a condition the root
*decides* false still hides its node silently, and the order of the findings is
untouched. `validates` keeps its default of true, its meaning, and its
admit-time shape check. `resolve/2` and `resolve_screen/3` are not touched *by
this amendment* - `resolve_screen/3`'s return is changed by the amendment
above, which states that and says why - and their diagnostics report an
undecidable condition whatever button is pressed, because no button is pressed
at resolution.

**One edge stays exactly where the amendment above left it, and this amendment
decides nothing about it.** A button's own `condition` may be the undecidable
one. Resolution then drops that button from the screen, so nothing on the
resolved screen declares `validates` at all, and the press falls to the
default: it validates, and the finding is raised. That the press validates is
what the `@doc` on `Riddler.Screens.validate_screen/4` already states for any
key naming no button on the resolved screen; that the finding then follows is
this amendment's rule applied to it, not something that `@doc` says. Neither is
changed here. Whether a press through a
button hidden by its own undecidable condition should reach the opt-out this
amendment carves out is a question this amendment does not answer.

**The public documentation of the opt-out needed no change.** The `@doc` on
`Riddler.Screens.validate_screen/4` (`lib/riddler/screens.ex`, read at
`4208433d6f318acd00870cf2b5929cb2ccd97a69`) and the matching passage in
`README.md` (read at the same SHA) both already say that a button declaring
`false` answers `:ok` without running a check, which is what lets a Back button
leave a half-filled screen. Under the first implementation of the amendment
above that sentence had become false. The code moving to what this amendment
decides is what makes it true again, so neither sentence is edited by the
commit this amendment lands in.

**The conformance corpus gains nothing and loses nothing here.** The one case
the finding's bead adds to `corpus/screens/validate_responses.json` presses no
button, so its stated answer is what this amendment leaves it. A case pressing
a non-validating button on a screen with an undecidable condition would pin
this amendment from the corpus side and is left for the corpus pass.

The code half is the same bead as the finding itself, whose commit is the one
that adds both the entry point taking the diagnostics behind the opt-out check
and the pair of tests pinning the two halves against one document, so neither
is citable at any earlier SHA. The behaviour is in Riddler.Screens.Validation,
which is `@moduledoc false` and no part of this package's surface, reached from
`Riddler.Screens.validate_screen/4` in `lib/riddler/screens.ex`.

---

Noted 2026-09-18. The three amendments above move from `proposed` to
`accepted`, each Status line flipped in place and nothing else in them
reworded. They are, in the order they appear: "the screen validated is the
screen shown", "an uncompilable pattern is the document's defect", and "the
per-button opt-out covers an undecidable condition".

Each was verified against `main` at `015f209` before the flip rather than
against the tree it was written on, because an amendment is accepted for what
the package does now. What was read, by anchor:

- The validation surface is `Riddler.Screens.validate_screen/3` and `/4`, taking
  `(document, screen_key, root, pressed_button_key \\ nil)` and resolving the
  screen against the root it is handed (`lib/riddler/screens.ex`, the two
  `validate_screen` clauses and their `@spec`s). `validate_responses/3` and `/4`
  are gone from the public surface; the name survives only as the corpus
  capability `screens.validate_responses` and its case file, which name a
  capability rather than a function.
- `resolve_screen/3` answers `{:ok, screen, diagnostics}`
  (`lib/riddler/screens.ex`, its `@spec` and body), so the single-screen call
  returns the diagnostics its resolution produced.
- An undecidable condition is the finding `response.undecidable` on the node
  carrying it, with `field` `"condition"`, reported wherever the pressed button
  validates (`lib/riddler/screens/validation.ex`).
- A `pattern` a question declares for the `pattern` format is held to being
  compilable at the document layer, as `document.invalid_pattern` on the field
  `pattern` and the node's key, and only where that format is declared
  (`lib/riddler/screens/type/text_question.ex`, `pattern_findings/1` and the
  private clauses under it). Response validation no longer reports that case and
  raises only for a question declaring the format and no pattern at all
  (`lib/riddler/screens/validation.ex`, the private `unreadable_pattern/1`). The
  shape check is the same code: a `pattern` that is not a string compiles to
  `:error` through the one compiler both layers share.
- A button declaring `validates` as `false` answers `:ok` for a screen carrying
  an undecidable condition, and a button that says nothing, or a key naming no
  button, still reports the finding (`lib/riddler/screens/validation.ex`, the
  pressed-button lookup defaulting `validates` to true). The keyless-button edge
  the third amendment names is still separately reported as
  `document.invalid_key` (`lib/riddler/screens/document.ex`).
- The `@doc` on `validate_screen/4` and the matching passage in `README.md` both
  still state the opt-out as the amendments say they do, and the schema's own
  description still reads as the second amendment quotes it, under the name the
  note above gives it, `priv/schemas/screen-document.schema.json`.

Two deferrals the amendments recorded have since been taken up or still stand,
and neither changes what is accepted here. The corpus case pair the third
amendment left "for the corpus pass" - a non-validating press and a validating
press on one screen carrying a condition the root cannot decide - is in
`corpus/screens/validate_responses.json`, stating exactly the rule that
amendment decides. The admit-side case for `document.invalid_pattern` that the
second amendment left for the same pass is not there yet; the response-validation
case whose pattern is `[0-9` states `ok: true`, as that amendment says it now
must.

One reading is recorded because it could have gone the other way. A separate
open defect has `Riddler.Template.compile/1` raising on some malformed input,
which sits under ADR-0003's compile contract. It does not bear on the second
amendment: the expression that amendment holds a document to is the `pattern`
format's, compiled by the one private regular-expression compiler in
Riddler.Screens.Validation, which answers `:error` rather than raising and
never reaches the template compiler. The two compile paths are distinct, and the
amendment's claim survives.

## Amendment, 2026-09-18: a keyless button cannot opt out, and a call naming no button never does

Status: accepted (2026-09-19)

Recorded 2026-09-18, bead rd-ncs. The amendment above, on the
per-button opt-out, names one case and declines it in these words: "Whether a
keyless button should be able to opt out at all is left open exactly as this
amendment found it." This amendment closes that question, and closes it the
other way from the behaviour the package ships. Every cite below is read at
`543f35275f05f735a34e88777201fa2e4beb1016`. The code half is a separate bead
and a separate commit; nothing here is citable from `lib/` until it lands.

### What the record now decides

**`validates` as `false` is meaningful only on a button that carries a key,
and only to a press that names that key.** The opt-out is a property of a
press, not of a node sitting on a screen. A button with no key cannot opt out
of anything, because nothing can name it and so no press can arrive through
it.

**`Riddler.Screens.validate_screen/3` never opts out.** It names no pressed
button, so there is no press to read `validates` from, and it validates the
resolved screen in full. The same holds of `validate_screen/4` handed a
pressed key of `nil`: an absent pressed key names no button, whatever nodes
the screen carries.

What the package does today is the other reading, and this amendment is the
reason to change it. Riddler.Screens.Validation finds the pressed button with
`node[:type] == "button" and node[:key] == key`
(`lib/riddler/screens/validation.ex:101`, the private `button?/2`, read at
`543f35275f05f735a34e88777201fa2e4beb1016`), and the arity-3 clause passes a
pressed key of `nil` (`lib/riddler/screens.ex:305` and `:306`, read at the same
SHA). A button node carrying no `key` at all reads `node[:key]` as `nil` too,
so the two absences compare equal, the private `opted_out?/2`
(`lib/riddler/screens/validation.ex:94` through `:99`, same SHA) answers true,
and the call answers `:ok` with every finding on the screen silenced at once
(`lib/riddler/screens/validation.ex:39` through `:41`, same SHA, where the
opt-out stands in front of the checks).

**The case is narrower than a document carrying such a button, and the rule
above is what it is measured against rather than a count of the calls it
reaches.** `opted_out?/2` is handed one resolved screen, so a validation of any
other screen of the same document is untouched. It takes the *first* node the
match finds, so a keyless button earlier on the screen carrying the default
hides a later one declaring `false`. And a button whose own condition the root
decides false is dropped from the resolved screen before validation is reached
at all (`lib/riddler/screens.ex:382` and `:397`, same SHA), so it declares
nothing. What is fail-open is an arity-3 validation of a resolved screen whose
first keyless button node declares `validates` as `false`.

**That is a defect, and the rule above is what makes it one.** The code half
pins the rule with a test that is red before its change and green after: the
arity-3 call, against a document whose screen carries a button declaring
`validates` as `false` and no key, reports the screen's findings rather than
`:ok`. Nothing here enumerates the sites that implement the rule as a complete
list; the rule is what is decided, and the test is what holds the package to it.

### Why the fail-closed reading is the only one this record admits

*Two absences comparing equal is not a host naming a button.* The amendment
above states where `validates` is read from: "`validates` is read from the
button the pressed key names on the resolved screen". A call passing `nil`
names nothing. That it nonetheless finds a node is an artefact of how a missing
key and a missing argument are both spelled, not a host saying which button the
visitor pressed.

*The purpose the record gives the opt-out does not reach this case.* The
Decision above says what the opt-out is for - "the opt-out is what lets a Back
button leave a half-filled screen without an error" - and the amendment above
builds its whole argument on that: "A Back press is the visitor's, and it is
their navigation rather than their submission." A button with no key is not a
Back button anyone pressed. Nobody left the screen through it, because nobody
could. The reason the amendment above gives for answering `:ok` is simply
absent here, and with it the answer.

*Answering `:ok` here is the behaviour the first amendment removed.* The reason
that amendment gives for the finding is carried in the package's own words:
treating the node as hidden and answering `:ok` "would accept a submission
nobody checked" (`lib/riddler/screens.ex:252` through `:254`, the `@doc` on
`validate_screen/3`, read at `543f35275f05f735a34e88777201fa2e4beb1016`); the
amendment above names the same removed behaviour as "a *submission accepted
unchecked*". That amendment carved one case out of the rule, and the carve-out
held because a non-validating press accepts no submission. The
arity-3 call is not a press at all: it is a host asking whether a set of
responses is good. Answering `:ok` to that question, on the strength of a node
nobody pressed, is exactly the accepted-unchecked submission the record refuses
- and it is worse than the case the first amendment found, because it silences
every finding on the screen rather than one.

*The document being defective does not make the answer safe.* A button with no
key is reported as `document.invalid_key`, from the keyless clause of the
private `key_findings/2` (`lib/riddler/screens/document.ex:495` through `:503`,
read at the same SHA), reached through `Riddler.Screens.Document.validate/1`.
That is a different door. A host that validates responses without having walked
the document door - which this package admits, `admit/1` and `validate/1` being
separate calls - is told nothing, and is told `:ok`. The record's own framing
of admit findings is that a document carrying one is still a document; a rule
that is only safe for hosts who checked is not a rule this record can rest a
silent `:ok` on.

*The screen validated is the screen shown.* The first amendment's rule is that
a rule stated about the screen the visitor was shown holds of the screen
validated. A keyless button is on the resolved screen and can be rendered; what
it cannot do is be pressed, because a press is a key. Reading it as the pressed
button makes the validated screen behave as though a press arrived that the
shown screen had no way to send.

### Why an amendment and not a note

The test this record states for itself is whether an entry changes what the
record decides, and the counterweight it states just as plainly is that a
decided reading "can remain a note because its decided reading takes nothing
away". This one takes something away: an `:ok` the package answers today, on a
call the amendment above describes in its own words as answering `:ok`. A
reader of the record as it stands would write a host against that sentence. So
this is not the `metadata` requiredness case, where deciding the open reading
changed nothing the record had decided.

It also bears on the amendment above as directly as an entry can, being a
qualification of the rule that amendment states, which the record names
elsewhere as the mark of an amendment rather than a note. The other test this
record uses - the uncompilable-pattern amendment's "a new refusal of documents
0.1.0 admits" - is not met and does not need to be: no document is refused
here, and that test is a sufficient reason for an amendment rather than a
necessary one.

### What is unchanged

Everything the three amendments above list as unchanged, and each of those
amendments apart from the one question this entry closes for the third of them.
`validates` keeps its default of true, its meaning on a keyed button, and its
admit-time shape check. A press through a keyed button declaring `false` still
answers `:ok` without running a check, for an undecidable condition and for
every other finding, exactly as the amendment above decides. A key naming no
button on the resolved screen still validates, because validating is what a
button that is not there carries. `resolve/2` and `resolve_screen/3` are not
touched, and their diagnostics are what they were.

**No line of this record is edited by this amendment.** The paragraph in the
amendment above that describes a call naming no button as "treated as a press
through it" stays exactly as written. It is a true description of what the
package did when it was written and of why that amendment declined the
question; a record shows its reasoning as it went, and this entry adds the
answer at the foot rather than rewriting the paragraph that posed it.

**One sentence of the public documentation becomes false and is edited by the
code half, not here.** The `@doc` on `Riddler.Screens.validate_screen/3`
carries the exception as a live rule - a call through the arity-3 form reports
the finding "unless the screen carries a button declaring `validates` as
`false` and no key at all" (`lib/riddler/screens.ex:257` through `:261`, read
at `543f35275f05f735a34e88777201fa2e4beb1016`). Under this amendment there is
no such exception. The bead that changes the behaviour changes that sentence in
the same commit. The `@doc` on `validate_screen/4` and the matching passage in
`README.md` need no change: both state the opt-out for a button the press
names, which is what it now is.

**The conformance corpus states nothing this amendment changes.** Every button
in `corpus/screens/validate_responses.json` carries a key (read at
`543f35275f05f735a34e88777201fa2e4beb1016`), so no case presses, or fails to
press, a keyless one. A case pinning this rule from the corpus side - the
arity-3 capability against a screen carrying a keyless non-validating button -
is left for the corpus pass.

**One edge stays where the amendment above left it.** Whether a press through a
button hidden by its own undecidable condition should reach the opt-out is
still unanswered, and this amendment does not reach it: that button carries a
key, and the question there is about resolution rather than about naming.

---

Noted 2026-09-18, beads rd-0yg, rd-uq9 and rd-pli. Three notes
by addition, each read against `main` at `9e5d667`. They narrow a claim an
amendment above makes about how far its own change reaches, say where the four
places the acceptance note lists as not yet lined up are now answered, and
record what a validation call does with the diagnostics of the resolution it
performs. None of them changes what this record decides, and none bears on the
amendment above.

**Three of the four things the first 2026-09-17 amendment names changed with
`resolve_screen/3`'s return, and one did not (rd-0yg).** That amendment's
section "A single-screen call returns its diagnostics" names four - that the
call is public, that it is "documented with executable examples that match on
`{:ok, screen}`", that it is "cited by ADR-0001 as the call that resolves one
named screen", and that it is "called inside this package by the corpus runner"
- and then says "Every one of those changes with the return." That holds of the
code and not of the record. In the one commit that carried the return
(`fc69b8d`), what changed was `resolve_screen/3`'s `@spec` and body and the one
`@doc` example that matched `{:ok, screen}`, which now matches
`{:ok, screen, diagnostics}` and asserts the diagnostics beside the screen
(`lib/riddler/screens.ex`, the `resolve_screen/3` `@doc`, `@spec` and clause,
read at `9e5d667`); the second example in the same `@doc`, which matches
`{:error, :no_such_screen}`, was untouched, that arm being unchanged. The corpus
runner's call changed too: it matches `{:ok, screen, _diagnostics}` and still
encodes the screen alone (`lib/riddler/corpus.ex`, the `"screens.resolve"`
clause, read at `9e5d667`). The list names one in-package caller and there are
two: `validate_screen/4` moved with the return in that same commit, matching
`{:ok, screen, _diagnostics}` at `fc69b8d` where it had matched
`{:ok, screen}`, while its own return was untouched. It binds those diagnostics
rather than dropping them today, which the third note below records
(`lib/riddler/screens.ex`, the `validate_screen/4` clause, read at `9e5d667`).
What is enumerated here is what moved with the return, not every line that
commit touched: it also added a sentence to this module's `@moduledoc` and a
paragraph to `resolve_screen/3`'s `@doc`, both stating the new return. ADR-0001
did not change with it, and the two citations it carried then had nothing to
change: that record named the call once as the function that "resolves one
named screen of it" and once in a provenance line naming the request that built
it beside `resolve/2`, and neither sentence states a return shape. That commit
touched `lib/riddler/screens.ex`, `lib/riddler/corpus.ex`, two test files and a
changelog fragment, and no file under `docs/adr/`. What ADR-0001 needed was an
entry of its own rather than a correction, and it has one: a dated note of
2026-09-18 on that record, which landed after the tree this entry was otherwise
read against and is read here at `a72788a`, draws the distinction as "Which
call resolves one named screen is unchanged; what that call returns is not what
it was when this record was accepted." The first of the four things listed is
the call's own public surface, and that did change: its `@spec` states the
return, and its being public is why the change is breaking rather than
internal. This record's own earlier sentences naming `resolve_screen/3` are
unchanged as well, and could not be otherwise: this record grows by addition, so
an amendment governs over them where it says it does and nothing above it is
reworded.

**The four places the acceptance note lists as not yet lined up are each
answered further down, and the list itself still reads as open (rd-uq9).** The
2026-09-15 acceptance note above opens that list "Four places where this record
and the code it describes do not yet line up are carried as notes by addition
rather than as corrections, each with a bead". Four is still the count at this
reading, and all four are answered below it. Nothing removes the list, because
this record grows by addition, so this note is the pointer the list cannot carry
itself. In the order the list gives them:

- The envelope shapes "stated here and not yet checked by `validate/1`" (rd-xxb)
  are answered by the entry opening "Noted 2026-09-17, bead
  rd-xxb.", whose one note is headed "The envelope and boolean shapes this
  record states are checked, one code each, and only where the document carries
  the field."
- The unreachable variant candidate, "which this record describes as dead weight
  without saying it is refused" (rd-d8e), is answered by the note headed "An
  unconditional variant candidate that is not last is an admit finding." in the
  entry opening "Noted 2026-09-17, beads rd-gwn, rd-d8e, rd-xvv
  and rd-xva."
- `resolve_screen/3` returning "a screen without the diagnostics its resolution
  produced, which this record does not decide either way" (rd-439) is decided by
  the amendment headed "Amendment, 2026-09-17: the screen validated is the
  screen shown", in its section "A single-screen call returns its diagnostics",
  which answers "It returns them."
- `metadata`'s `name`, `description` and `domain`, "named here as what the block
  carries without a requiredness rule" (rd-xvv), are answered by the note headed
  "None of `metadata`'s `name`, `description` and `domain` is required." in that
  same four-note entry of 2026-09-17.

Where a later entry answers an item on that list, that entry is where the answer
now is; the list stands as the account of what was open on 2026-09-15.

**A validation call returns no diagnostics, and the two halves of the
diagnostics its resolution produced go different ways (rd-pli).**
`Riddler.Screens.validate_screen/3` and `/4` answer
`:ok | {:error, [Finding.t()]} | {:error, :no_such_screen}`
(`lib/riddler/screens.ex`, both `@spec`s, read at `9e5d667`), and the arity-3
form is the arity-4 form called with no button named. Neither return carries
`missing_variables` or `undecidable_conditions`. That is not a discard. The
arity-4 body resolves through `resolve_screen/3`, takes the `diagnostics` beside
the screen and hands both to the check (`lib/riddler/screens.ex`, the
`validate_screen/4` clause, read at `9e5d667`), which turns each undecidable
condition into a `response.undecidable` finding on the node carrying it, with
`field` `"condition"`, and never reads `missing_variables` at all
(`lib/riddler/screens/validation.ex`, `validate/4` and the private
`undecidable_findings/1`, read at `9e5d667`). A press that opted out reaches
neither half and answers `:ok`, which is the qualification the third 2026-09-17
amendment records. That amendment's "What is unchanged" states the other half -
"`missing_variables` still becomes no finding" - and the reason is the lenient
rendering this record already decides: a variable a template wanted and the root
did not carry renders as the empty string, which the `@doc` on
`validate_screen/3` puts as "So is a variable a template wanted and the root did
not carry - that renders as the empty string, is reported in
`missing_variables`, and is no finding." Only a condition decides whether a
question was asked at all, and only that half bears on whether a visitor can be
held to an answer. So the decided reading is that a call returning no screen
surfaces the undecidable half as findings and lets the missing-variable half go
unreported, and a caller who wants a screen's diagnostics asks
`resolve_screen/3` for them, that being the call this record decides returns
them. This note states the contract the package ships and changes nothing.

---

Noted 2026-09-18, beads rd-cay, rd-qr5 and rd-x6t. Three notes
by addition, read against `main` at `474a963`. Two of them settle and then
record the one case the pattern amendment above leaves with response
validation; the third re-states where a phrase the note above cites first
appears. None of them changes what this record decides, and none changes what
any amendment above decides.

**A format declared without the parameter it reads stays a response-time
finding (rd-cay).** The amendment above headed "an uncompilable pattern is the
document's defect" closes its section "One case stays with response validation"
on a question it declines: "Whether a format declared without the parameter it
reads should itself be a document finding is a question this amendment does not
decide." It is decided here, and the answer is no. A question that declares
`format` as `pattern` and declares no `pattern` at all raises nothing at admit,
exactly as that section describes, and response validation is where it is
reported. The reason is the mark that amendment sets for itself: a new admit
finding here would refuse documents this version admits, and would refuse them
for a defect the response-time clause already reports, with the field naming
the parameter the question left out. What is decided is only which layer
reports the defect, and that is the layer reporting it today. The decided
reading takes nothing away - no document that validates clean stops doing so,
no finding is renamed or moved, and no new code is named - so this is a note
and not an amendment, on the test the note above states when it declines to
name a code for a question this record leaves open: doing so "would change what
this record decides, and that is an amendment's work, not a note's". A recorded
no names no code and changes nothing this record decided.

**The finding that one case carries was reworded, and this is what it now says
(rd-qr5).** The move the amendment above records leaves response validation
answering a single case on the `pattern` field, and the wording that case
inherited described a pattern as unusable where there is no pattern to be
unusable. The change that carried the move reworded it. The finding is
`response.format`, its `field` is `pattern`, and its message reads, character
for character:

> this question asks for a response in the form of a pattern and declares none, so nothing can satisfy it

(`lib/riddler/screens/validation.ex`, the private `pattern_finding/1`, read at
`474a963`). The amendment above says response validation "answers
`response.format` with the field `pattern`", and says nothing about the
message; this note is where that text is recorded, because a host may match on
a message rather than on a code and this record is where a host reads what a
finding means. The field is what marks this case out rather than the code:
`response.format` is still what every other format check raises, and those
carry the field `format` (the same file, the private `format_finding/2`, read
at `474a963`), so the only response finding naming the field `pattern` is this
one. Nothing here changes a finding, a code, a field or a message.

**Where "schema-valid means admitted" first appears, and who adopts it
(rd-x6t).** The note above of 2026-09-17 closes its third bullet by calling
that phrase "the conclusion that passage draws from it in its own words, that
schema-valid means admitted". The attribution points one step downstream of
where the phrase originates. It is the document schema description's own
closing words, which read "A validator holding this schema and a runtime
admitting the same value therefore agree: schema-valid means admitted."
(`priv/schemas/screen-document.schema.json`, read at `474a963`; the same
sentence closes that description under the file's earlier name at both SHAs the
bullets around it cite, `342c790` and `27f9d91`). This record adopts the phrase
rather than coining it, and does so twice. The passage above beginning "The
schema is the fourth reading and it is wider still" attributes it where it
belongs, as "the thing the schema's own description already says"; the
amendment above, under "What the record now decides", carries it forward as
"so that schema-valid means admitted". So the chain reads: the schema's
description states it, two passages of this record adopt it, and the note above
cites the second of those two. Nothing that note presents as a quotation is
inexact and its substance stands; what is corrected is the one clause of
attribution, stated here once rather than adjusted again.

---

Noted 2026-09-18, beads rd-5v2, rd-6kl and rd-hky. Three notes
by addition, read against `main` at `0214837`. The first two decide the two
questions the note above on shape checks carries as open, and decide both by
recording what this record and the code already do; the third says which block
an earlier reference names. None of them changes what this record decides, and
none changes what any amendment above decides.

**None of the schema version, the document id and a screen's title is required
(rd-5v2).** The note above headed "Each is a shape check and none of them is a
requiredness check" states the reading and carries the question open. It is
decided here, and the answer is that none of the three is required: a document
that omits any of them, or all three, is admitted and validates clean, exactly
as it does today. Three surfaces say so, and none of them is changed. The
schema requires `screens` of a document and `nodes` of a screen and nothing
else (`priv/schemas/screen-document.schema.json`, read at `0214837`). The
runtime's three checks each answer an absent field with no finding, by
matching `nil` in a clause head before they judge anything - the private
`schema_version_findings/1`, `id_findings/1` and `title_findings/1` in
`lib/riddler/screens/document.ex`, read at `0214837`, the first two reached
through `envelope_findings/1` and the third through `screen_findings/1`. And
this record, from this note's date, says the same rather than leaving the
question to be inferred from the other two. What the note above gives as its
reason for stopping is the reason for the answer: requiring a field this
record names would refuse documents riddler 0.1.0 and 0.2.0 admit, and a new
refusal is an amendment's work. A recorded no takes nothing away, names no
code and moves no finding, so this is a note. What it settles is that the
three surfaces now agree about presence as well as about shape - absent is
admitted, present is shape-checked - and a host that needs an id or a schema
version present enforces that itself, or holds the document to the schema.

**An explicit JSON `null` is admitted on the three envelope and screen fields
and refused on the three node fields, and both arms stay (rd-6kl).** The note
above states that split and carries open the question of which of the two
answers should hold for all six. It is decided here, and the decision is that
neither arm moves. The split was probed again rather than reasoned about, one
document per field through `Riddler.Screens.Document.admit/1` and then
`validate/1` at `0214837`: `"schema_version": null`, `"id": null` and a
screen's `"title": null` each validate clean, and `"required": null`,
`"validates": null` and `"style": null` each raise exactly one finding,
`document.invalid_required`, `document.invalid_validates` and
`document.invalid_style` respectively. The difference is the accessor and
nothing else. The three node checks read the field with `Map.fetch/2` and so
see `{:ok, nil}`, which is not what an absent key gives them (the private
`required_findings/1` in `lib/riddler/screens/type/text_question.ex`, and the
private `validates_findings/1` and `style_findings/1` in
`lib/riddler/screens/type/button.ex`, all read at `0214837`); the envelope and
title checks match `nil` in a clause head and cannot tell a declared `null`
from an omission.

Each arm stays for its own reason, and in neither case is the reason that the
split is tidy. Refusing a `null` on the envelope and screen fields would mean
`admit/1` recording absence separately from `nil` - a change to the admitted
struct, and a new refusal of documents 0.2.0 admits. Accepting a `null` on the
three node fields would remove three findings 0.2.0 ships. Each arm is
therefore the conservative one for the fields it governs, and recording them
is what this note does rather than making them agree.

The schema is stricter than the runtime on one half of the six and silent on
the other, which is worth stating because it is not what a reader expecting
the schema to be uniformly stricter would find. It types `id` and
`schema_version` and a screen's `title`, so an explicit `null` on any of those
three is not schema-valid and the runtime admits there what the schema
refuses. It does not describe `required`, `validates` or `style` at all - the
node definition names `condition`, `key`, `nodes` and `type`, and does not
close the object - so an explicit `null` on those three is schema-valid and
the finding is the runtime's alone (`priv/schemas/screen-document.schema.json`,
read at `0214837`). The schema stays what its own description says it is, the
statement of "exactly what makes a JSON value a screen document at all"; a
host that wants the envelope held to the types this record states validates
against the schema before it calls the runtime.

**Which block the opt-out amendment's single-note reference names (rd-hky).**
The amendment above headed "the per-button opt-out covers an undecidable
condition" writes, under "Why an amendment and not a note", the sentence "The
single-note block, of its own note:" and gives after it the quotation "it
changes nothing this record decides, and it does not bear on the amendment
above." Two single-note blocks stand above that reference, so its description
does not pick out one of them on its own. The block it names is the one
opening "Noted 2026-09-17, bead rd-xxb. One note by addition,
read against `main` at `342c790`." The quotation that follows the description
resolves uniquely: the other single-note block, the one opening "Noted
2026-09-17, bead rd-mnp. One note by addition, read against
`main` at `4208433`.", accounts for itself in different words, as recording
"nothing new about the document" and as changing "nothing either amendment
above decides". Nothing in that section's argument moves, and the
generalisation it draws holds of both blocks; no citation in it fails. What
is stated here is only which block it meant.

---

Noted 2026-09-18, bead rd-7lu. One note by addition, read
against `main` at `3ff9a42`. It records a naming decision and what follows from
it for a host, and changes no answer this record gave.

**`response.undecidable` keeps its `response.` prefix by decision, and this one
is the recorded exception rather than the pattern.** The question the code's
name raised was whether it should move to a prefix naming the call, since the
finding is not about a response. It does not move, and the reason is that it is
published. The code string ships in riddler 0.2.0
(`lib/riddler/screens/validation.ex`, the private `undecidable_finding/1`, read
at the tag `v0.2.0`, `a3ee6e6`), where the `@doc` on
`Riddler.Screens.validate_screen/3` lists it beside its three siblings and calls
a finding's `code` "a stable `code`". It is also the expected `code` of three
cases in the conformance corpus, in `corpus/screens/validate_responses.json`,
among them the case named "A condition the root cannot decide is a finding, not
a silent pass: the question is neither held to its requirement nor let through"
and the case named "The validating button on that same screen returns the
finding the root could not decide" (read at `3ff9a42`; those two carry the code
at the tag `v0.2.0` as well, the third having been added since). A rename would
change a published finding code and restate what those cases assert, and would
buy a name and nothing else: no document would be admitted or refused
differently, and no host would read a finding it does not read today. The next
finding of this kind - one about the call rather than about the visitor - takes
a prefix naming the call when it is first written, while naming it is free.

**What the prefix does not tell a host.** A host that matches on the `response.`
prefix to decide that a finding belongs beside the field the visitor is editing
will pick this one up with the rest, and nothing the visitor types clears it: a
condition that could not be decided reports that the root the host handed in
does not carry what the document asks about, which the `@doc` above puts as "a
defect in the call rather than a property of the visitor". Its `field` is
`"condition"` rather than a field of the question
(`lib/riddler/screens/validation.ex`, `undecidable_finding/1`, read at
`3ff9a42`), and the passage of this record beginning "A validation call returns
no diagnostics" says where it comes from. A host that wants that placement
matches the code in full rather than its prefix.

**The siblings are not uniformly about the visitor either, so the prefix carries
less than it looks like it carries.** The three listed beside it in that `@doc`
are `response.required`, `response.format` and `response.out_of_range`. Two of
them are about what the visitor typed in every case they raise: `required` is
unanswered when the response is absent or is a string of whitespace, and
`out_of_range` is a number outside a bound the question declares
(`lib/riddler/screens/validation.ex`, the private `required_finding/1` and
`range_finding/5`, read at `3ff9a42`). `response.format` is about what the
visitor typed in every case but one: the case the note above headed "The finding
that one case carries was reworded, and this is what it now says" records, whose
`field` is `pattern` and which fires for a question declaring the `pattern`
format and declaring no pattern at all - a defect in the document, which no
response can satisfy. So the statement this record makes is the negative one: a
`response.` code does not by itself say that what the visitor typed is what the
finding is about, and two codes in that set already show it.

**Why a note and not an amendment.** The text above this entry decides nothing
about what a code's prefix means; it names codes one at a time and says of each
what it reports. So recording that the prefix does not partition findings by who
can clear them contradicts no rule stated above and takes nothing away: no
document that validates clean stops doing so, no code, field or message moves,
and no new refusal is added. A recorded decision to leave a published name
where it is changes no answer this record gave.

---

Noted 2026-09-18, bead rd-d9n. Three notes by addition, read
against `main` at `90f5930`, with the code half that makes the first two true
in the same request at `b67dea5`. Nothing above is changed; each paragraph
below says what the text above means now.

**The three things that leave a condition undecided are one finding, by
decision.** The amendment above headed "the screen validated is the screen
shown", in its section headed "An undecidable condition is a finding", decides
that a condition that cannot be decided against the root answers a finding
rather than `:ok`, and leaves "the finding's code to the bead that raises it".
The code that was raised, `response.undecidable`, is reached by
three unrelated things: a condition that compiles and that this root leaves
undecided, a condition that is not valid predicator at all, and a condition
that is not a string (`lib/riddler/screens/validation.ex`, the private
`cause/2`, read at `b67dea5`). It stays one code for all three, and the reason
is fail-closed rather than tidy. The second and the third are each already a
document finding, `document.invalid_condition` on the same node and the same
field (`lib/riddler/screens/document.ex`, the private `condition_findings/2`
and `compile_condition/2`, read at `b67dea5`), and that remains where an author
fixing the document is told about them. But nothing obliges a host to call
`Riddler.Screens.Document.validate/1` before it resolves, and a host that does
not is the one this check stands for: narrowing the code to the
genuinely-undecided case would let a document the parser refused resolve and
validate clean, which is the silent pass the amendment above removes. What
tells the three apart is the `message`, which now names which of them fired.
The `code`, the `field` `"condition"` and the `node_key` are what they were, so
a host switching on the code reads what it read before
(`lib/riddler/screens/validation.ex`, the private `undecidable_finding/2`, read
at `b67dea5`; the three are pinned one case apiece in
`test/riddler/screens/validation_test.exs`, the describe block "which of the
three things left a condition undecided", read at `b67dea5`).

**It carries the place it is given, and invents none.** The rule is not one
about the three causes, and it is worth stating on its own because the causes
do not settle it: the finding carries a place exactly when the parser or the
evaluator hands one back, and `nil` otherwise. A condition that is not valid
predicator is always located, because the refusal the parser answers with
carries a position as a field it requires. A condition that is not a string
never reached the parser and is never located. A condition that compiles falls
both ways, and which way is a property of the error the evaluator answers
rather than of the cause. The inputs driven against this code half at
`b67dea5`, under a root of `%{"context" => %{"n" => 5}, "responses" => %{}}`,
are examples of both and not an enumeration of them: `"is_business"` and
`"nosuch(1)"` come back located at line 1, column 1 and `"1 / 0 > 1"` at line
1, column 3, the evaluator answering an error that carries a position;
`"context.is_business == true"` and `"context.n > 'a'"` come back
`{:ok, :undefined}` and `"context.n + 1"` comes back `{:ok, 6}`, which are not
errors and carry no place, so the finding carries none. What decides the field
is therefore the shape the dependency answers with, and of the five error
structs `predicator` 9.4.1 defines, one requires a position, three carry it as
an optional field that may be `nil`, and one has no such field at all. The
finding takes it through Riddler.Finding.position/2, which builds the map
only from a positive line and a positive column and answers `nil` for anything
else (`lib/riddler/finding.ex`, `position/2` and its fallback clause, read at
`b67dea5`). The message and the field cannot disagree about whether there is
one: the place is appended to the sentence from the position rather than from
the numbers it was built out of
(`lib/riddler/screens/validation.ex`, the private `span/1`, read at
`b67dea5`). Reading the condition a second time is what makes this possible,
and the validation entry point is handed the whole root rather than the
responses inside it so that the second reading runs against the same root the
first did (`lib/riddler/screens.ex`, the `validate_screen/4` clause, and
`lib/riddler/screens/validation.ex`, `validate/4`, both read at `b67dea5`). The
published diagnostics gain nothing: `undecidable_conditions` is still a list of
`%{key: ..., condition: ...}`, which is what the Typespecs section above states
and what `resolve_screen/3` answers, and a key added to it would be a new
public field for something only the response check reads.

**A count in ADR-0001 moves with this, and belongs to that record.** The note
in `docs/adr/0001-riddler-one-package.md` headed "`Riddler.Finding` carries a
source position, and this record is where that is decided" says under "Which
findings carry it" that three sites in `lib/` set the field and no others, and
names `response.undecidable` among the findings that leave it `nil`; the
amendment below it headed "a placeless parse refusal is a finding with a nil
position" restates that count as still three. After the change recorded above
there are four sites, and `response.undecidable` is the fourth. That record
also files the `nil` this change removes as one of three defects recorded
"rather than explained", on the ground that "a record cannot be made true about
behaviour that is wrong", so the count moving is what it anticipated rather
than something it decided against. Saying so is all this paragraph does:
ADR-0001 is where its own count is stated and where it is restated.

**Why a note and not an amendment.** The test the records state in their own
words is whether the entry changes an answer the record gave: an entry is an
amendment where "the rule stated above answers a call one way, and this entry
answers the same call another". No rule stated above answers a call one way and
is answered another here. This record decides that an undecidable condition is
a finding on the node carrying it, with `field` `"condition"`, reported wherever
the pressed button validates, and every one of those is what it was: no
document that validates clean stops doing so, no document that is refused stops
being refused, no code, field or node key moves, and no refusal is added. That
the catch-all was left as it stands is a recorded decision to leave behaviour
where it is, which the records treat as a note, and deciding a question the
record left open is not the test either: this record already says so, in the
sentence "Deciding an open question and changing what the record decides come
apart, and it is the second that governs." What is decided above stays a note
on the same ground the note above that sentence gives for itself, that "its
decided reading takes nothing away, and so changes nothing this record had
decided". One thing this entry does move is the
`message`, which the single-note block above it names among what it left where
it was; a message is not part of what this record decides, which names codes
and fields and never a sentence, and the block above accounts for its own entry
rather than for this one.

---

Noted 2026-09-18, bead rd-7ue. One note by addition, read
against `main` at `26b52cc`. It answers the one edge the amendment above names
as left open, and answers it by recording what this record already decides and
what the package already does. Nothing above is changed, and no answer this
record gave moves.

**A button whose own condition the root could not decide is not on the resolved
screen, so a press naming its key validates that screen in full.** Two
amendments above leave this edge open in their own words, and both say so in
their "What is unchanged" sections. The amendment headed "the per-button
opt-out covers an undecidable condition", whose `Status:` line reads
`accepted (2026-09-18)`, carries there a paragraph opening "One edge stays
exactly where the amendment above left it, and this amendment decides nothing
about it." and closing "Whether a press through a button hidden by its own
undecidable condition should reach the opt-out this amendment carves out is a
question this amendment does not answer." The amendment headed "a keyless
button cannot opt out, and a call naming no button never does", whose `Status:`
line reads `proposed`, ends its own section with the same edge in different
words: "Whether a press through a button hidden by its own undecidable
condition should reach the opt-out is still unanswered, and this amendment does
not reach it: that button carries a key, and the question there is about
resolution rather than about naming."

The answer is that the press does not reach the opt-out. What happens is
already written down, between those two sentences of the accepted amendment:
"A button's own `condition` may be the undecidable one. Resolution then drops
that button from the screen, so nothing on the resolved screen declares
`validates` at all, and the press falls to the default: it validates, and the
finding is raised." What that amendment declines is only whether that is what
should happen, and the rule that settles it is the one it states itself, under
"What the record now decides", about where `validates` is read from -
"`validates` is read from the button the pressed key names on the resolved
screen" - together with what the same passage says of a press that names none:
"A press through a button that says nothing, and a press through a key naming
no button on the resolved screen, both still report it." A button the document
says may not be shown is not on the resolved screen, so the press names no
button there. It is the second of those two cases and not the first, and the
opt-out is not weighed and refused so much as absent: there is no node for it
to read `validates` from.

**What the package answers, driven at this reading.** The screen the test below
uses is a signup screen carrying, among its nodes, two required questions
keyed `first_name` and `email` and a Continue button, given in addition a Back
button keyed `account_back` that declares `validates` as `false` and carries a
condition of its own, `context.is_business == true`, under a root that carries
no `context` at all. Resolution drops the Back button:
`Riddler.Screens.resolve_screen/3` answers a screen whose node keys do not
include it, and reports the condition in its diagnostics as
`%{key: "account_back", condition: "context.is_business == true"}`. The keyed
press of `account_back`, with `first_name` blank and `email` absent, answers
`{:error, _}` with three findings in this order - `response.undecidable` on
`account_back`, `response.required` on `first_name`, `response.required` on
`email` - which is the same list, finding for finding, that a press of the
Continue button on that screen answers. The first finding's `field` is
`"condition"` and its `message` reads, character for character:

> the condition "context.is_business == true" could not be decided against the root this screen was validated with, so whether this question was asked of the visitor is not established

That is pinned by the test named "does not opt its keyed press out, because the
press names no button that is there", in the describe block "a button hidden by
its own undecidable condition" of
`test/riddler/screens/validation_test.exs`.

**Where in the code the two halves meet, and why the drop comes first.**
Resolution decides a node's condition before anything validates, and for a node
sitting directly on the screen, which is the node this entry and its test are
about, one path down through `lib/riddler/screens.ex` does it. `resolve_one/3`
hands the screen's nodes to `resolve_nodes/3`; `resolve_nodes/3` asks `shown/3`
about each node in turn; `shown/3` asks `decide/3`; `decide/3` answers
`{true, diagnostics}` for a node carrying no `condition`, and otherwise calls
`evaluate/4` with the condition and the node's key; and `evaluate/4` is where a
condition that could not be decided answers false while recording the condition
through `undecidable/3`. That recording is the `_undecidable ->` arm of the
`case` inside `evaluate/4`'s clause for a condition that is a binary, which
answers `{false, undecidable(diagnostics, key, condition)}`; the other
`evaluate/4` clause, for a condition that is not a binary, answers the same
pair without a `case`. `shown/3` turns that false into `{nil, diagnostics}`,
which is all it does with it. `resolve_nodes/3` is what leaves the node out:
reducing over the screen's nodes, its `{nil, diagnostics}` arm answers
`{acc, diagnostics}` - the accumulator it was handed, unchanged, beside the
diagnostics `shown/3` answered with, which in this case are the updated ones
carrying the recorded condition - so the node never enters the list the
resolved screen carries. A node reached as a variant's candidate takes a second
route to the same place: `decide/3`'s other caller is `winner/3`, which walks a
variant's candidates in order, and a candidate whose condition is undecidable
takes the false arm there too, so `winner/3` passes it over and considers the
next with the diagnostics `decide/3` just updated - driven at this reading, a
variant whose first candidate is a button declaring `validates` as `false` with
the condition `context.is_business == true` and whose second is an
unconditional Continue button resolves, under the root above, to the node keys
`["first_name", "account_continue"]` with `undecidable_conditions` carrying
`%{key: "account_back", condition: "context.is_business == true"}`, and the
keyed press of `account_back` answers the findings a press of
`account_continue` answers, so the condition is recorded, the candidate is not
on the resolved screen, and the press validates in full exactly as above. Every
function named so far in this paragraph is private, sits in
`lib/riddler/screens.ex`, and is read at `26b52cc`. Validation is then handed
that resolved screen, and the opt-out searches its nodes alone for a node that
is a button and whose `key` equals the pressed key
(`lib/riddler/screens/validation.ex`, the private `opted_out?/2` and
`button?/2`, read at `26b52cc`). A dropped button is not among them, so the
search finds nothing and the call takes the validating arm. The public
documentation already states the consequence without naming this route to it:
the `@doc` on `Riddler.Screens.validate_screen/4` says "A key that names no
button on the resolved screen validates too, because the default is what a
button that is not there carries." (`lib/riddler/screens.ex`, read at
`26b52cc`).

**Why the carve-out's reasoning does not reach this case.** The amendment that
made the carve-out argues from who is charged for a defect: "A defect in the
call is the host's. A Back press is the visitor's, and it is their navigation
rather than their submission." That argument is about which findings a
navigating visitor should be held at the screen by, and it presumes a door the
document offers. Here the document says the door may not be shown, or rather
says nothing decidable about whether it may: the condition the host's root
could not decide is the button's own, so whether the visitor was ever offered
that Back button is exactly what is not established. Answering `:ok` on the
strength of a node the visitor cannot be shown to have been able to press
would silence every finding on the screen on the say-so of a condition nobody
could decide, which is a wider `:ok` than the carve-out ever granted. The host
is told what it needs in the same breath: the undecidable condition is reported
as a finding on the button, and reported again in the diagnostics of every
resolution of that screen whatever is pressed. The condition is the defect to
fix, and fixing it restores the Back button and with it the opt-out.

**Why a note and not an amendment.** The test these records state for
themselves is whether an entry changes an answer the record gave, and deciding
a question the record left open is not that test: "Deciding an open question
and changing what the record decides come apart, and it is the second that
governs." This record had left this question open and said so twice, in the two
sentences quoted at the head of this entry, so there is no answer above to
change. Two sentences above could nonetheless be read as reaching this case,
and each is governed by a disclaimer in the very amendment that carries it. The
amendment headed "the per-button opt-out covers an undecidable condition" opens
"What the record now decides" with "A button declaring `validates` as `false`
answers `:ok` for the screen it submits even when that screen carries a
condition the root could not decide", and qualifies that sentence in the
paragraph below it with where `validates` is read from; the same amendment's
"What is unchanged" section says of this edge that "this amendment decides
nothing about it". The amendment headed "a keyless button cannot opt out, and a
call naming no button never does" lists among what is unchanged that "A press
through a keyed button declaring `false` still answers `:ok` without running a
check, for an undecidable condition and for every other finding, exactly as the
amendment above decides", and that same amendment's last paragraph says of this
edge that it "is still unanswered, and this amendment does not reach it". A
record cannot both answer a call and say that it does not, and where the two
readings of one entry differ it is the one the entry states
about itself that holds. What is decided here takes nothing away either: no
document that validates clean stops doing so, no document that is refused stops
being refused, no code, field, message or node key moves, no refusal is added,
and no line of `lib/` changes with this entry. A recorded decision to leave
behaviour where it stands is what these records treat as a note.

---

Noted 2026-09-18, bead rd-ve3. One note by addition, read
against `main` at `c05df20`. It records what the amendment above already
decides looks like from the submission side, and changes no answer this record
gave.

**An uncompilable `pattern` is not re-checked at submission, so a host that
does not validate the document accepts any response to that question's pattern
check.** The amendment above headed "an uncompilable pattern is the document's
defect", whose `Status:` line reads `accepted (2026-09-18)`, is what decides
where the defect is reported: "A defect reported from two layers is worse than
one reported late, and the response was never what was wrong: nothing a
visitor could type satisfies an expression that does not compile." Response
validation therefore answers nothing at all for such a question's pattern
(`lib/riddler/screens/validation.ex`, the private `unreadable_pattern/1`, read
at `c05df20`), and the finding a host reads is the document's
`document.invalid_pattern` (`lib/riddler/screens/type/text_question.ex`, the
private `declared_pattern_findings/2`, read at `c05df20`). A host that
validates responses and not documents runs no check the author's expression
was written to impose.

**The decision is kept, and the gap is closed by saying it rather than by
re-checking.** The defect is the author's, one layer reports it, and the layer
the record names is document validation; re-checking compilability at
submission would report one defect from two layers, which is the thing the
amendment above refuses. What was missing was that nothing told a host to
look, so the `@doc` on `Riddler.Screens.validate_screen/3` carries it in a
sentence of its own, added by this bead's own commit and so citable at no
earlier SHA. The checks beside the pattern are unaffected: a `required`
question whose pattern does not compile is still unanswered when its response
is blank, and a sibling question's `format` still refuses what it refused.

**What the package answers, driven at this reading.** A checkout screen
carrying one `text_question` keyed `card_field` that declares `format` as
`pattern`, `pattern` as `[0-9` and `required` as true, beside a Pay button
declaring no `validates`. `Riddler.Screens.Document.validate/1` answers
`{:error, _}` with one finding, `document.invalid_pattern`, whose `field` is
`"pattern"`, whose `node_key` is `"card_field"` and whose `message` reads,
character for character:

> the pattern "[0-9" is not an expression the pattern format can compile, so nothing could satisfy it

Under a root whose `responses` carry `card_field` as `"not digits at all"`,
`Riddler.Screens.validate_screen/3` answers `:ok`, and so does the arity-4
form pressing `card_pay`. Under a root whose `card_field` is a string of
whitespace, the arity-3 call answers `{:error, _}` with one finding,
`response.required` on `card_field`. That is pinned by the test named "an
uncompilable pattern constrains no response here, and the checks beside it
still run", in the describe block "the formats" of
`test/riddler/screens/validation_test.exs`. The test above it in that block,
named "a pattern that is not a usable regular expression is the document's
finding, not a response's", pins the boundary itself; this one pins what
follows from it for a host.

**Why a note and not an amendment.** The test these records state for
themselves is whether an entry changes an answer the record gave, and this
entry gives the same answer the amendment above gives, from the other side of
the same call. Nothing is taken away: no document that validates clean stops
doing so, no document that is refused stops being refused, no code, field,
message or node key moves, no refusal is added, and no behaviour in `lib/`
changes with this entry.

---

## Amendment, 2026-09-18: a value of the wrong type in a field the schema types is not a document

Status: accepted (2026-09-26)

Recorded 2026-09-18, beads rd-f9k, rd-w5i and rd-rp3. The
document schema and the runtime agreed in one direction only: a value the
schema calls a document was admitted, but a value it refuses for holding the
wrong JSON type in a field it types was admitted too, with a finding or with
none. This amendment makes admission refuse what the schema refuses in those
fields, so that the two agree in both directions there, and retires the two
codes that nothing but such a value ever raised. Every cite below of the
package before this change is read at
`ef87a50ac596ab3ce5f2ed3138c035626470fc4e`. The code half is in the same
request; the functions it adds or changes are cited by name, and none of them
is citable at an earlier SHA.

### What the record now decides

**A value of the wrong JSON type in a field the document schema types is not
a document.** The schema types eight scalars: the envelope's `id` and `kind`
as strings and its `schema_version` as an integer, a screen's `key` and
`title` as strings, and a node's `key`, `type` and `condition` as strings
(`priv/schemas/screen-document.schema.json`, read at
`ef87a50ac596ab3ce5f2ed3138c035626470fc4e`). A value of any other JSON type
in one of them, `null` included, is refused by
`Riddler.Screens.Document.admit/1`, which answers `nil` for it, as the schema
does. For `schema_version` the wrong type is a value that is not an integer,
and an integer is what the schema's draft counts as one: a number with no
fractional part, so `1.0` is admitted. A field that is absent is not refused,
exactly as before. The check is the private `typed?/2` in
`lib/riddler/screens/document.ex`, against the three lists of typed fields
beside it.

**A `nodes` on a node whose type reads none is held to the schema's type for
it and then dropped.** The schema types `nodes` on every node as a list of
nodes; the runtime reads it only on `variant`. On a node of any other type,
known or not, a `nodes` that is not a list of nodes is not a document, and a
list of nodes - each one a node admission would take - is admitted and dropped
with no finding, as any field a type does not name is (the private
`unread_nodes/1` in `lib/riddler/screens/document.ex`).

What each field answered before and answers now, one document per row, each
put through `admit/1` and then `validate/1`; the two "before" columns are
measured at `ef87a50ac596ab3ce5f2ed3138c035626470fc4e`, and the schema refuses
every row's input:

| Field | A value of another type, not `null` | `null` | Now |
|---|---|---|---|
| envelope `id` | admitted, `document.invalid_id` | admitted, no finding | not a document |
| envelope `kind` | admitted, `document.unknown_kind` | admitted as `screens`, no finding | not a document |
| envelope `schema_version` | admitted, `document.invalid_schema_version` | admitted, no finding | not a document |
| screen `key` | admitted, `document.invalid_key` | admitted, `document.invalid_key` | not a document |
| screen `title` | admitted, `document.invalid_title` | admitted, no finding | not a document |
| node `key` | admitted, `document.invalid_key` | admitted, `document.invalid_key` | not a document |
| node `type` | admitted, `document.unknown_type` | admitted, `document.unknown_type` | not a document |
| node `condition` | admitted, `document.invalid_condition` | admitted, `document.invalid_condition` | not a document |
| `nodes` on a `heading` | admitted, no finding | admitted, no finding | not a document |
| `nodes` on a type the registry does not know | admitted, `document.unknown_type` | admitted, `document.unknown_type` | not a document |

The value of another type measured in each row: `7` for every string field
but `condition`, which took `true`; the string `"1"` for `schema_version`; the
string `"two"` for `nodes`. A heading carrying a list of one `text` node is
schema-valid, and it was admitted with no finding before and is now.

**`document.invalid_id` and `document.invalid_title` are retired.** Each was
raised for an `id` or a screen `title` that is there and is not a string
(`lib/riddler/screens/document.ex`, the private `id_findings/1` and
`title_findings/1`, read at `ef87a50ac596ab3ce5f2ed3138c035626470fc4e`). No
document `admit/1` takes carries such a value now, so neither code has a value
left to be raised for, and both checks are removed from `validate/1`. A string
`id` or `title` was never a finding, so no document that validated clean
before stops doing so. That holds of a struct `admit/1` builds; a struct a
host builds itself can still carry an `id` or a `title` that is not a string,
and unlike a key or a condition of the wrong type, whose clauses stay (below),
such a struct raised `document.invalid_id` or `document.invalid_title` at
`ef87a50ac596ab3ce5f2ed3138c035626470fc4e` and now raises neither, the field
passing `validate/1` unreported.

**The other codes the wrong-typed values raised keep the values that still
reach them.** `document.unknown_kind`, `document.invalid_schema_version`,
`document.invalid_key`, `document.unknown_type` and
`document.invalid_condition` are each raised by a value the schema admits: a
kind no runtime knows, a version other than 1, a key that is not lower snake
case or is absent, a type the registry does not know or an absent one, and a
condition that does not parse. Each is stated by a case in
`corpus/screens/admit.json`. The clauses of `validate/1` that answer a key or
a condition that is not a string stay (the private `key_findings/2` and
`condition_findings/2` in `lib/riddler/screens/document.ex`), and so does the
matching clause of response validation (the private `cause/2` in
`lib/riddler/screens/validation.ex`). `admit/1` never builds a struct that
reaches them now; a struct a host builds itself can, and those clauses are
what keep `validate/1` and response validation answering such a struct rather
than raising.

**The corpus states the refusals.** `corpus/screens/admit.json` carries one
case per typed scalar, a case for a `kind` written as `null`, a case for a
`nodes` that is not a list on a `heading`, and a case admitting a `heading`
carrying a list of nodes with no finding. The agreement check between the
schema and the admission corpus in `test/riddler/corpus_test.exs`, the test
named "admits exactly the values the admission corpus calls documents", now
compares both directions: it binds the schema's answer with a generator, where
it had bound it with a bare match that a comprehension also reads as a filter
and that dropped every value the schema refuses before the comparison ran.

### Why an amendment and not a note

`docs/adr/README.md` states the test these records use: an entry is an
Amendment where "the rule stated above answers a call one way, and this entry
answers the same call another", and a new refusal is one of the two marks it
names as "each sufficient for an Amendment without being necessary". This
entry carries both. It refuses documents 0.1.0 and 0.2.0 admit. And it answers
three calls the record had answered the other way:

- The note above of 2026-09-17 for bead rd-xxb names `document.invalid_id` for
  "an `id` that is not a string" and `document.invalid_title` for "a screen
  `title` that is not a string". Those values are no longer documents, and the
  two codes are retired.
- The note above of 2026-09-18 for bead rd-6kl decides that an explicit `null`
  on the schema version, the document id and a screen's title stays admitted,
  under the words "neither arm moves". That arm moves: each of those three
  `null`s is not a document. The node arm that note records - a `null`
  `required`, `validates` or `style` raising its finding - does not move,
  because the schema does not type those fields and a `null` there is
  schema-valid.
- The note above of 2026-09-18 for bead rd-d9n says of a condition that is not
  valid predicator and one that is not a string that "The second and the third
  are each already a document finding". The third is now not a document. The
  response finding that note describes keeps all three of its causes, and the
  third is reached now only by a struct a host builds itself.

### What is unchanged

`priv/schemas/screen-document.schema.json` is not edited. An absent field is
admitted, as the note above for bead rd-5v2 decides. The admitted struct has
the same shape: `admit/1` tells an absent field from a `null` one by reading
the decoded map, not by recording absence on the struct, so the change the
note above for bead rd-6kl names as the cost of refusing a `null` is not
needed. Every document the schema admits answers what it answered before,
finding for finding, and no message changes.

**Two things this entry does not reach.** A `metadata` written as `null` is
still admitted, with no finding, while the schema refuses it
(`lib/riddler/screens/document.ex`, the private `admit_metadata/1`); it is not
one of the typed scalars this entry decides, and it is left where it stands.
And a `schema_version` of `1.0` is admitted, as the schema's integer, and then
raises `document.invalid_schema_version` from `validate/1`, which compares the
version with the integer 1 (the private `schema_version_findings/1` in
`lib/riddler/screens/document.ex`); whether that number is version 1 is not
decided here either.

---

Noted 2026-09-18, beads rd-lgi and rd-5uc. Two notes by
addition, each read against `main` at `6a3ee40`. The first records what the
per-button opt-out does with a button key that is not a string, and why that is
left where it stands; the second says where the pattern compiler two passages
above name now lives, and where three line cites in the keyless-button
amendment above land today. Nothing above is changed, and neither note changes
what this record decides.

**A button key that is not a string is the document's defect, and the opt-out
is deliberately not hardened against it (rd-lgi).** The Decision above says
that every node has a `key` matching `[a-z][a-z0-9_]*`, and the amendment above
headed "a keyless button cannot opt out, and a call naming no button never
does" makes `validates` as `false` "meaningful only on a button that carries a
key, and only to a press that names that key". Neither says what a key that is
there and is not a string does to a press, and the package answers it this way.
`Riddler.Screens.Document.admit/1` answers `nil` for a document whose button
carries `7`, `0`, `false`, `true` or `null` as its key (the private `typed?/2`
in `lib/riddler/screens/document.ex`), so such a key reaches response
validation only on a struct a host builds itself. On such a struct,
`Riddler.Screens.Document.validate/1` reports the key as
`document.invalid_key` with a `node_key` of `nil` (the private `key_findings/2`
in the same file, its clause for a key that is there and is not a string).
Response validation compares the pressed key with the node's key as they are
(the private `button?/2` in `lib/riddler/screens/validation.ex`), so on a
button keyed `7` that declares `validates` as `false`, a press of `7` answers
`:ok`, and a press of `"7"` names no button and validates in full. The test
named "a press equal to a non-string button key reaches that button's
opt-out", in the describe block "a node key the record does not admit" of
`test/riddler/screens/validation_test.exs`, pins those two answers and the
document finding; it is added by this entry's own request and so is citable at
no earlier SHA.

That is left where it stands. The defect is the document's, and the layer this
record names for it already reports it; the schema refuses such a key, and so
does admission. What the amendment above removed was an `:ok` reached with no
host naming anything, two absences comparing equal. A press equal to a
non-string key is a host naming, in the same term it wrote onto the struct, the
button it built, so the opt-out is still reached only through a button a press
names, which is the condition that amendment sets. Hardening `button?/2` to
match only a string key would add a second rule about keys to response
validation, for a struct `admit/1` never builds.

**Why a note and not an amendment.** The test these records state is whether an
entry changes an answer the record gave: an entry is an amendment where "the
rule stated above answers a call one way, and this entry answers the same call
another". No rule above answers a press equal to a key that is not a string,
and this entry records the answer the package already gives: no document that
validates clean stops doing so, no code, field, message or node key moves, no
refusal is added, and no code in `lib/` changes with it: the request that lands
it edits two comments in `lib/riddler/screens/compilers.ex` and nothing else
under `lib/`. Deciding a question the record left open is not the test either: "Deciding an open question and
changing what the record decides come apart, and it is the second that
governs."

**The pattern compiler two passages above place in Riddler.Screens.Validation
is `compile_pattern/1` in Riddler.Screens.Compilers, and three line cites in
the keyless-button amendment above land on other lines today (rd-5uc).** The
amendment above headed "an uncompilable pattern is the document's defect" says
of the function the document check compiles through "That function is in
Riddler.Screens.Validation", and the note above opening "Noted 2026-09-18.
The three amendments above move from `proposed` to `accepted`" calls it "the
one private regular-expression compiler in Riddler.Screens.Validation". Each
was true of the module on its date. The function is now `compile_pattern/1` in
Riddler.Screens.Compilers (`lib/riddler/screens/compilers.ex`), a `def`
marked `@doc false` in a module marked `@moduledoc false`, and both checks call
it there: the response check from the private `pattern/2` in
`lib/riddler/screens/validation.ex`, and the document check from the private
`usable?/1` in `lib/riddler/screens/type/text_question.ex`. "Private" in the
second passage reads as no part of the package's surface: the function was a
`def` marked `@doc false` on that note's date as well (read at `aa3e89d`). What
each passage says of the function is as true in its new module: the document
check and the format compile through the one function, and it answers `:error`
rather than raising and never reaches the template compiler. The note of
2026-09-18 on the move in `docs/adr/0001-riddler-one-package.md` says the same
of that record's passages and of these two; this is ADR-0002's own entry.

The amendment above headed "a keyless button cannot opt out, and a call naming
no button never does" cites three places in `lib/riddler/screens/validation.ex`
by line, each read at `543f35275f05f735a34e88777201fa2e4beb1016`: `:101` for
the private `button?/2`, `:94` through `:99` for the private `opted_out?/2`, and
`:39` through `:41` for where the opt-out stands in front of the checks. Each
was right at that SHA, and none lands on its function now. Read at
`6a3ee40a5f914a4208c0ff756fbee43249edccbd`, `button?/2` is line 172.
`opted_out?/2` is lines 160 through 167, in two clauses: the first, at line
160, answers `false` for a pressed key of `nil` and was added by that
amendment's code half, and the second, at lines 162 through 167, is the search
the amendment describes. The opt-out stands in front of the checks at lines 48
through 50, the head of `validate/4` and the `if` whose true branch answers
`:ok`. The function names are the anchors those cites resolve by; the lines
here are where they resolve at this reading.

**Why a note and not an amendment.** Naming the module a function now lives in
and saying where three cites land changes no answer this record gave: no
finding code, field, position or refusal moves with the file or the lines, and
each passage says of the function what it said before.

---

Noted 2026-09-18, beads rd-32y and rd-c2x. Notes by addition,
each read against `main` at `07b86e6759baad64b995004b971f86d4346f4672` unless
it names another SHA. Nothing above is changed; each paragraph below says what
the text above means now. In order, they are about the amendment above headed
"a keyless button cannot opt out, and a call naming no button never does",
about wording in earlier notes of 2026-09-18, and about the note headed
"`response.undecidable` keeps its `response.` prefix by decision, and this one
is the recorded exception rather than the pattern."

**The keyless-button amendment is an amendment on the mark of a qualification,
not on what it takes away (rd-32y).** Its section "Why an amendment and not a
note" quotes the counterweight this record states, that a decided reading "can
remain a note because its decided reading takes nothing away", and stops
there. The sentence it quotes, in the opt-out amendment's own "Why an
amendment and not a note", goes on: "and so changes nothing this record had
decided. Deciding an open question and changing what the record decides come
apart, and it is the second that governs." What "takes nothing away" is
measured against is therefore what the record had decided. The keyless-button
amendment measures it against the package instead, naming as what it takes
away "an `:ok` the package answers today". Measured against the record, the
case it closes had been left open: the opt-out amendment says of it "this
amendment decides nothing about it" and "Whether a keyless button should be
able to opt out at all is left open exactly as this amendment found it", and
the keyless-button amendment calls the paragraph there that describes a call
naming no button as "treated as a press through it" "a true description of
what the package did when it was written".
So the counterweight does not settle the classification by itself. What
settles it is the mark the amendment gives in its next paragraph, "a
qualification of the rule that amendment states" - the rule that `validates`
is read from the button the pressed key names - and `docs/adr/README.md` names
qualifying a rule an Amendment above states as one of two marks "each
sufficient for an Amendment without being necessary". On that mark it is an
amendment, and its `Status:` line is not touched here.

**The hidden-button edge stays outside that amendment because the button is
not on the resolved screen, key or no key (rd-32y).** The amendment's last
paragraph gives its reason for not reaching the edge as "that button carries a
key, and the question there is about resolution rather than about naming."
The first clause asserts what the amendment does not establish, and it is not
what places the edge outside it. A condition the root could not decide answers
false exactly as a condition the root decides false does (the private
`evaluate/4` in `lib/riddler/screens.ex`), and a node whose condition answers
false is not shown. A node directly on a screen is answered `nil` and left off
the resolved screen (the private `shown/3` in the same file), and a variant
candidate is passed over for the candidate after it (the private `winner/3` in
the same file); either way the resolved screen does not carry it. So such a
button declares nothing to validation whether or not it carries a key, and
nothing the amendment decides about naming reaches it. The second clause is
the reason, and it stands. The note headed "A button whose own condition the
root could not decide is not on the resolved screen, so a press naming its key
validates that screen in full." answers the edge on this ground.

**Both examples in the amendment's paragraph on how narrow the case is are
examples, and each has a sibling (rd-32y).** The paragraph opening "The case
is narrower than a document carrying such a button" says that `opted_out?/2`
"takes the *first* node the match finds, so a keyless button earlier on the
screen carrying the default hides a later one declaring `false`". A keyless
button earlier on the screen declaring `validates` as `true` hides the later
one just as surely: the match took the first keyless button whatever it
declared, and only a `false` on that first one opted out (the private
`opted_out?/2` in `lib/riddler/screens/validation.ex`, read at
`543f35275f05f735a34e88777201fa2e4beb1016`). The same paragraph says that "a
button whose own condition the root decides false is dropped from the resolved
screen"; a button whose condition the root could not decide is dropped the
same way, as the paragraph before this one says. Neither example overstates,
and the paragraph states the case itself in its last sentence, with the
examples as instances of it rather than a list. The first example and its
sibling describe the package before that amendment's code half: at this
reading `opted_out?/2` answers `false` for a pressed key of `nil` in its first
clause, so no keyless button is matched and neither of those two hiding cases
arises. The second example and its sibling still hold at this reading, since
resolution still leaves such a button off the resolved screen; what is past is
only that the drop narrowed a keyless opt-out, there being none now to narrow.

**In the entry directly below the keyless-button amendment, "none bears on the
amendment above" means that none of its notes changes an answer that amendment
gave (rd-32y).** That entry closes its opening with "None of them changes what
this record decides, and none bears on the amendment above." The amendment
above it is the keyless-button amendment, and what the clause says of it is
that none of that entry's notes changes an answer it gave. The phrase "bears
on" is looser than that; the answer is the thing meant.

**Of the three node fields the note on an explicit `null` names, `required` is
a text question's and `style` and `validates` are a button's (rd-32y).** The
note headed "An explicit JSON `null` is admitted on the three envelope and
screen fields and refused on the three node fields, and both arms stay"
speaks of "the three node fields" without saying which node type carries
which. `required` is among the fields `Riddler.Screens.Type.TextQuestion`
names, and `style` and `validates` are among those
`Riddler.Screens.Type.Button` names (each module's `fields/0`). The finding
that note records for a `null` is raised on a node of the type that names the
field. On a node of any other type the field is not named, and `admit/1`
drops it: for a type the registry knows, admission takes only the fields that
type names (the private `admit_typed/3` in `lib/riddler/screens/document.ex`),
and for a type it does not know, only `type`, `key` and `condition` (the
private `admit_common/1` in the same file). A document `admit/1` builds
carries nothing there, so nothing is raised for it.

**Two phrases in the note deciding that none of the schema version, the
document id and a screen's title is required (rd-32y).** "Three surfaces say
so, and none of them is changed" reads more exactly as "none of them moves":
the third surface it names is this record, which gains that note. And "names
no code", in "A recorded no takes nothing away, names no code and moves no
finding", means that it names no finding code; the same paragraph names
functions.

**A rename of `response.undecidable` would tell no host about a defect it is
not told about today; what it would change is the code string (rd-c2x).** The
note headed "`response.undecidable` keeps its `response.` prefix by decision,
and this one is the recorded exception rather than the pattern." says that a
rename "would buy a name and nothing else: no document would be admitted or
refused differently, and no host would read a finding it does not read
today." The last clause is loose: a rename changes the code string a host
matches on, which the same sentence says in its opening words, "A rename would
change a published finding code". The claim is about which findings are
raised, and it reads exactly as: no host would be told about a defect it is
not told about today. The same defects would be reported, on the same nodes
and fields; only the code string would change, and that is the cost the
sentence names.

**The next finding of this kind is expected to take a prefix naming the call;
that sentence is an intention, not a rule (rd-c2x).** The same note closes its
paragraph with "The next finding of this kind - one about the call rather than
about the visitor - takes a prefix naming the call when it is first written,
while naming it is free." Read as a rule, it decides how a code nobody has
written yet is to be spelled. `docs/adr/README.md` says what a note records -
"a note records where something already decided renders, or what a sentence
already accepted was about" - and the spelling of a code not yet written is
neither. The test it states for an amendment, whether the entry changes an
"answer the record gave", is not met either, because no answer above says how
such a code is spelled. So the sentence changes no answer, and as a rule it
would decide something a note does not record. It stands as what it can be
inside a note: the next finding of this kind is expected to take a prefix
naming the call when it is first written, while naming it is free. Nothing
here makes that binding; a rule for how finding codes are spelled would be
decided in an entry that carries a `Status:` line and can be accepted, not in
a note.

**Why a note and not an amendment.** `docs/adr/README.md` states the test
these records use: whether the entry changes an "answer the record gave", an
entry being an amendment where "the rule stated above answers a call one way,
and this entry answers the same call another". No note here answers a call
another way. Each says what a sentence above means, completes a quotation,
gives a reason, widens an example, or names which type carries a field, and
the last states as an intention what was phrased as a rule. No document that
validates clean stops doing so, no document that is refused stops being
refused, no code, field, message or node key moves, no refusal is added, no
`Status:` line changes, and no line of `lib/` changes with this entry.

---

Noted 2026-09-19. The amendment above headed "a keyless button cannot opt out,
and a call naming no button never does" moves from `proposed` to `accepted`,
its Status line flipped in place and nothing else in it reworded. The
amendment headed "a value of the wrong type in a field the schema types is not
a document" stays `proposed`; this entry does not reach it.

It was verified against `main` at `ade824f` before the flip rather than
against the tree it was written on, because an amendment is accepted for what
the package does now. It said of itself that "the code half is a separate bead
and a separate commit; nothing here is citable from `lib/` until it lands".
That commit is on `main` as `e07daba`, so the rule was read in `lib/` rather
than in the behaviour the amendment described. Every cite was re-located by
anchor at `ade824f`:

- A call naming no pressed button never opts out: the private `opted_out?/2`
  answers false for a pressed key of `nil` before any node is looked at
  (`lib/riddler/screens/validation.ex:160`), and `validate/4` consults it in
  front of the checks (the same file, `:49`).
- A keyless button node is never the pressed button: the private `button?/2`
  is reached only with a key that is not `nil` (the same file, `:172`).
- `Riddler.Screens.validate_screen/3` passes a pressed key of `nil`
  (`lib/riddler/screens.ex:320`), so it validates the resolved screen in full.
- The `@doc` sentence the amendment named as becoming false has been edited by
  the code half as it said: the arity-3 `@doc` now says a keyless button
  declaring `validates` as `false` "is no exception"
  (`lib/riddler/screens.ex:274`). The `@doc` on `validate_screen/4` and the
  README passage on `validates` still state the opt-out for the button a press
  names.
- A button with no key is still `document.invalid_key`, from the keyless clause
  of the private `key_findings/2` (`lib/riddler/screens/document.ex:526`).
- The rule is pinned by "the arity-3 form presses no button and validates",
  "does not opt out a press of nil handed to the arity-4 form" and "does not
  opt the arity-3 call out when a later keyless button declares the opt-out"
  (`test/riddler/screens/validation_test.exs:398`, `:452` and `:476`).

The corpus case the amendment left "for the corpus pass" has since been taken
up and states exactly the rule it decides: "A screen carrying a button with no
key declaring that it does not validate is checked in full when the call
presses no button, because nothing can press a button nothing can name"
(`corpus/screens/validate_screen.json:1328`), expecting the screen's
`response.required` finding. Its sentence that every button in the case file
carries a key is a claim about the file at the SHA it labels, and holds there.
The edge it left outside itself, a press through a button hidden by its own
undecidable condition, is answered by the note above headed "**A button whose
own condition the root could not decide is not on the resolved screen, so a
press naming its key validates that screen in full.**", on the ground a later
note above gives for keeping it outside the amendment; this entry does not
reach it. The later notes above that read the amendment's wording, and the
readings they give, stand under the acceptance. CI on `main` at `ade824f` is
green.

---

Noted 2026-09-26. The amendment above headed "a value of the wrong type in a
field the schema types is not a document" moves from `proposed` to
`accepted`, its Status line flipped in place and nothing else in it reworded.
With it, every amendment in this record reads accepted.

It shipped in riddler 0.3.0, the commit tagged `v0.3.0` (`97f5b18`) and
published on Hex; its code half is `11f0457` (request 77), which the tag
contains, and the 0.3.0 changelog's `Fixed` section states both the refusal
and the retired codes. It was re-verified at the tag, every cite re-located by
anchor there; none of the code it cites has moved on `main` since. What was
read:

- `Riddler.Screens.Document.admit/1` refuses a wrongly typed scalar through
  the private `typed?/2`, a field that is absent being not its question, and
  a `nodes` on a node whose type reads none through the private
  `unread_nodes/1`, in `lib/riddler/screens/document.ex`.
- `document.invalid_id` and `document.invalid_title` appear nowhere under
  `lib/`, and `id_findings/1` and `title_findings/1` are gone.
- The clauses of the private `key_findings/2` and `condition_findings/2` for a
  value that is not a string stay, as the amendment says.
- `test/riddler/corpus_test.exs` carries "admits exactly the values the
  admission corpus calls documents".
- `priv/schemas/screen-document.schema.json` is byte-identical between the
  amendment's `ef87a50` and the tag.
- The two things the amendment does not reach are still where it left them:
  the private `admit_metadata/1` admits a `metadata` written as `null`, and
  the private `schema_version_findings/1` compares the version with the
  integer 1.

The later notes above that read the amendment stand under the acceptance.

---

## Amendment, 2026-10-20: two choice node types, `choice_question` on `answer_options` and `boolean_question`

Status: accepted (2026-10-20, riddler 0.4.0)

Recorded 2026-10-20, bead rd-6oi. The Decision above reserves `answer_options`
for the select question types and builds none of them, and its Consequences
say "Nothing here decides the select question types: the field name is
reserved, the behavior is not." This amendment decides them. The two types,
their fields, the response each submits, `required`, the selection bounds and
what becomes of a `format` on either were ruled by the operator, 2026-10-19.
The option's shape in detail, the reach of the schema step and what
resolution does to an option label were decided by the conductor under a
standing consent, 2026-10-20. The rest - the order of the response checks,
the finding codes and the other details below that no ruling above names -
was ruled by the operator, 2026-10-20. Every cite below of the package as it stands is read at
`2842007b0eecc81db0b968f49d4a8ec40a19b5aa`. The code half is separate
requests (bead rd-39p for admission, resolution, the schema step and the
corpus; bead rd-9xt for response validation). Nothing below is citable from
`lib/` until they land, so what they add is described here, not cited.

### What the record now decides

**The node types are `heading`, `text`, `text_question`, `choice_question`,
`boolean_question`, `button` and `variant`.** The select question types the
Decision reserved `answer_options` for - "a choice question, a multi-select" -
are one type, `choice_question`, whose `select` says whether the visitor picks
one option or several; a lone yes-or-no is a second type, `boolean_question`.
A type per widget (a single select, a multi select and a checkbox, each its
own type) is not taken: the widget is a hint a renderer reads, and the
response shape is fixed by `select`. A document naming either type is refused
`document.unknown_type` by the package as it stands (the private
`node_findings/1` in `lib/riddler/screens/document.ex`, and the module
attribute `@types` in `lib/riddler/screens/registry.ex`, which names neither);
once the code half lands it is admitted, with the findings below.

**A `choice_question` carries `label`, `select` and `answer_options`, and
optionally `style`, `required`, `min_selections`, `max_selections` and
`format`.**

- `label` is what the visitor is asked, a template in the ADR-0003 subset, as
  a text question's is.
- `select` is required and is `"one"` or `"many"`. It fixes the shape of the
  response: one string under `"one"`, a list of strings under `"many"`.
- `answer_options` is required: a non-empty, ordered list of options, in the
  order the visitor is shown them. An option is an object carrying `value` and
  `label`, and neither is optional. `value` is what the response holds when
  the visitor picks that option: a string matching the key pattern
  `[a-z][a-z0-9_]*`, so that a condition or a template can compare a response
  with it as written, and unique among the question's own options. It is not
  a key: two questions may both offer `adult`, and `document.duplicate_key`
  compares the keys of screens and nodes only, as before. `label` is what the
  visitor reads, a template in the subset. A field an option carries beyond
  those two is dropped at admit with no finding, as a node field its type does
  not name is (the note above of 2026-09-17 for beads rd-gwn, rd-d8e, rd-xvv
  and rd-xva, the one headed "A node field this version does not know is
  dropped at admit, with no finding."). In particular an option carries no
  `condition` in this version.
- `style` is a widget hint, a string from an open set the renderer owns, as a
  button's `style` is: `radio` and `dropdown` are the names offered for
  `select: "one"`, and `checkboxes` and `list` for `select: "many"`. A
  renderer given no hint picks a widget by the number of options. This
  package checks that a `style` is a string and nothing more, as it does a
  button's (the private `style_findings/1` in
  `lib/riddler/screens/type/button.ex`): a name it does not list, or one
  offered for the other `select`, is passed through, because presentation is
  not this package's to enumerate.
- `required` is a boolean defaulting to false. True means the visitor picks
  at least one option.
- `min_selections` and `max_selections` are read only under
  `select: "many"`. Each is a non-negative integer, an integer being what the
  schema's draft counts as one (a number with no fractional part); where both
  are declared `min_selections` is not above `max_selections`, and neither is
  above the number of options.
- `format` is carried and never consulted, as the paragraph after next says.

**A `boolean_question` carries `label`, and optionally `required` and
`format`.** It is a lone checkbox or toggle. `label` is a template in the
subset. Its response is `true` or `false`. `required` is a boolean defaulting
to false, and true means the response must be `true`: the shape of "tick to
agree to the borrowing rules", where an unticked box is the visitor declining
rather than an empty field. It carries no `style`; one written on it is dropped
at admit as a field its type does not name.

**A `format` on either type is a field nothing consults.** It is carried onto
the admitted node and through resolution, and nothing reads it: admission
raises no `document.unknown_format` for it, whatever it names, and response
validation applies no format to the response. That is what
`Riddler.Screens.Type.TextQuestion`'s moduledoc says of a `pattern` on a
question that does not ask for the `pattern` format, "a field nothing
consults", and it raises no finding in this version.

**The response each type submits** is addressed `responses.<key>` by the
question's key, as every response is.

| Type | `select` | The response | Nothing selected |
|---|---|---|---|
| `choice_question` | `"one"` | one option's `value`, a string | absent, `null` or `""` |
| `choice_question` | `"many"` | a list of distinct option values, in any order | absent, `null` or `[]` |
| `boolean_question` | - | `true` or `false` | absent or `null` |

**Response validation checks every choice and boolean question on the
resolved screen, and raises at most one finding for each.** Today a node that
declares neither `required` nor `format` has nothing checked (the module
attribute `@declaring_fields` in `lib/riddler/screens/validation.ex`); a
choice question is checked whatever it declares, because its options are a
declaration, and a boolean question is held to its shape. The checks run in
this order, and the first that applies is the question's finding:

1. Nothing is selected, as the table above says what that is for each type. A
   required question of either type answers `response.required`. One that is
   not required answers nothing, and its bounds are not consulted: an empty
   selection is accepted whatever its `min_selections`, as a blank text
   response on a question that is not required is accepted whatever its
   format (the private `checks/2` in `lib/riddler/screens/validation.ex`).
2. The response is not the shape its type and `select` fix: a list under
   `"one"`, a string under `"many"`, a list holding a value that is not a
   string or holding one value twice, or anything but `true` or `false` for a
   boolean question. `response.invalid_shape`.
3. A required boolean question whose response is `false` answers
   `response.required`: required means the response must be `true`.
4. A value is one no option of the question carries. `response.not_an_option`,
   one finding naming every such value. Values are compared as written; none
   is trimmed or folded.
5. Under `"many"`, fewer values than `min_selections` or more than
   `max_selections`. `response.out_of_range`, its `field` naming the bound.

A question a condition hid is not on the resolved screen, so it is not checked
and a response addressed to it is not read: the screen validated is the screen
shown, as the amendment above headed "the screen validated is the screen
shown" decides. A required choice question that is hidden cannot fail. A
question whose `select` is neither value is the document's defect, reported at
admit; response validation reads no shape from it and raises nothing for its
response beyond `response.required`, as it raises nothing for a format name the
package does not know (the private `check/3` clause for an unknown name in
`lib/riddler/screens/validation.ex`). A button declaring `validates` as `false`
opts a screen carrying choice questions out exactly as it does any other.

**Resolution renders each option's `label` and leaves its `value` as
written.** A resolved choice question is the question with no `condition`,
its `label` rendered, and `answer_options` in the same order with each
option's `label` rendered against the root as a text field is and its `value`
untouched. A variable an option label wants and the root does not carry
renders as the empty string and is reported in `missing_variables` under the
question's key, as for any template on the node. The rule above that "`text`,
`label` and `placeholder` are templates" now reads with an option's `label`
beside them; an option's `value`, `select` and `style` are literal text. An
option label is not a field of the node itself, so it is not among the fields
`Riddler.Screens.Document.template_fields/0` returns, and the code half
renders and refuses it beside that list.

**The schema step: `priv/schemas/screen-document.schema.json` types
`answer_options` on a node whose `type` is `choice_question`.** It types it as
an array whose items are objects, each item's `value` and `label` a string
where present, and it does so with the draft's conditional (`if` the node's
`type` is `"choice_question"`, `then` the property). A wrong-typed
`answer_options` on a choice question - not an array, `null`, an item that is
not an object, a `value` or a `label` that is not a string - is therefore not a
document, and `Riddler.Screens.Document.admit/1` answers `nil` for it, as the
amendment above headed "a value of the wrong type in a field the schema types
is not a document" decides for every field the schema types. Requiredness stays
out of the schema, as everywhere in it: an absent or empty `answer_options`,
and an option missing its `value` or its `label`, are findings against an
admitted document. `select`, the bounds and the uniqueness of option values are
findings too, not schema.

The schema's own descriptions move with it. The node definition's
`description` says that only the fields every node shares are described there
and that the fields a type names are carried through untouched, and the
root's `description` says the schema describes the envelope, the screen and
the common node fields and nothing more. Each is reworded by the code half to
name the one conditional: `answer_options` on a `choice_question` is the one
field a type names that the schema types. That qualifies the Consequences
sentence above, "It enumerates the envelope, the screen and the common node
fields", by that one field. Nothing else in the schema moves.

The conditional, rather than typing the field on every node as the schema
types `nodes`, is what keeps an answer the package gives today. A
`text_question` carrying `answer_options` as a list of strings is admitted with
the field dropped and no finding: the case in `corpus/screens/admit.json` named
"A question carrying answer_options, the field reserved for the select question
types, is admitted with no finding" states it, and the test named "does not
carry answer_options, the field reserved for question types this version does
not build" in `test/riddler/screens/document_test.exs` pins it. That does not
change. On every node but a choice question, `answer_options` is a field the
type does not name, untyped by the schema and dropped at admit whatever it
holds. Typed on every node, it would make that case not a document. Naming one
type in a conditional does not enumerate the types: a validator holding an
older schema, without the conditional, admits every choice question, so a host
carrying a document through it is not refused on the way, which is the reason
the Decision gives for leaving `type` an open string.

**The finding codes.** Every finding below carries the question's key as its
`node_key`, as every node finding does, and a `field` naming what it is about.
The messages are the code half's, in the register of the existing findings, and
the enumeration stays the code half's tests' as the Decision delegates it; this
table names the codes.

| Code | Raised for | Reused or new |
|---|---|---|
| `document.missing_field` | a choice question without `label`, `select` or `answer_options`; a boolean question without `label` | reused, its meaning unchanged |
| `document.invalid_select` | a `select` that is there and is neither `"one"` nor `"many"` | new |
| `document.empty_answer_options` | an `answer_options` that is an empty list | new |
| `document.invalid_option` | an option with no `value`, a `value` not matching `[a-z][a-z0-9_]*`, or an option with no `label` | new |
| `document.duplicate_option_value` | a `value` two options of one question carry | new |
| `document.invalid_template` | an option `label` holding a construct outside the template subset | reused: a template field holding such a construct, which an option label now is |
| `document.invalid_selection_bounds` | a `min_selections` or `max_selections` on a question whose `select` is not `"many"`, one that is not a non-negative integer, a `min_selections` above `max_selections`, or either above the number of options | new |
| `document.invalid_required` | a `required` that is there and is not a boolean, on either type | reused: a question's `required` |
| `document.invalid_style` | a choice question's `style` that is there and is not a string | reused: `Riddler.Screens.Document`'s moduledoc describes it for a button's `style`, and it now reads for any node whose type names `style` |
| `response.required` | nothing selected on a required choice question; a required boolean question whose response is absent, `null` or `false` | reused |
| `response.invalid_shape` | a response not of the shape its type and `select` fix | new |
| `response.not_an_option` | a value no option of the question carries | new |
| `response.out_of_range` | under `"many"`, fewer values than `min_selections` or more than `max_selections` | reused, its `field` naming the bound |

### Typespecs

A contract for the code half, as the record's own typespecs are. An admitted
option is atom-keyed, as an admitted node is, and a resolved question has the
same shape with no `:condition` and its labels rendered.

```elixir
@type answer_option :: %{value: String.t(), label: String.t()}

# :type is "choice_question"; :select is "one" or "many".
@type choice_question :: %{
        :type => String.t(),
        :key => String.t(),
        optional(:condition) => String.t(),
        :label => String.t(),
        :select => String.t(),
        :answer_options => [answer_option()],
        optional(:style) => String.t(),
        optional(:required) => boolean(),
        optional(:min_selections) => non_neg_integer(),
        optional(:max_selections) => non_neg_integer(),
        optional(:format) => term()
      }

# :type is "boolean_question".
@type boolean_question :: %{
        :type => String.t(),
        :key => String.t(),
        optional(:condition) => String.t(),
        :label => String.t(),
        optional(:required) => boolean(),
        optional(:format) => term()
      }

# What a visitor submits under responses.<key>: one value under "one",
# a list of distinct values under "many".
@type choice_response :: String.t() | [String.t()]
@type boolean_response :: boolean()
```

### Worked examples

These are from patron registration, a visitor becoming a library patron
through a few screens, the example world the repository names for new
teaching text. The examples above keep their two domains.

A library card choice, one option, required, with the hint for radio buttons:

```json
{
  "type": "choice_question",
  "key": "card_type",
  "label": "Which library card would you like, {{ responses.first_name }}?",
  "select": "one",
  "style": "radio",
  "required": true,
  "answer_options": [
    { "value": "adult", "label": "Adult card" },
    { "value": "child", "label": "Child card (under 13)" },
    { "value": "senior", "label": "Senior card (65 and over)" }
  ]
}
```

Validated against `responses.card_type`: `"senior"` is `:ok`; `"teen"` is
`response.not_an_option`; `["adult"]` is `response.invalid_shape`, a list
where one value is asked for; and no response at all is `response.required`.

Reading interests, several options, at most three, not required, with an
option label that is a template:

```json
{
  "type": "choice_question",
  "key": "reading_interests",
  "label": "What do you like to read?",
  "select": "many",
  "style": "checkboxes",
  "max_selections": 3,
  "answer_options": [
    { "value": "fiction", "label": "Fiction" },
    { "value": "history", "label": "History" },
    { "value": "science", "label": "Science" },
    { "value": "graphic_novels", "label": "Graphic novels" },
    { "value": "local_authors", "label": "Books by {{ context.branch_name }} authors" }
  ]
}
```

`["fiction", "history"]` is `:ok`, and so is `[]`, since the question is not
required. Four values are `response.out_of_range` with `field` naming
`max_selections`. `["fiction", "fiction"]` is `response.invalid_shape`.

Resolved against a root whose `context.branch_name` is `Riverside`, the
question loses nothing but its template source: the last option reads
`{ "value": "local_authors", "label": "Books by Riverside authors" }`, every
`value` is as written, and the `style` and `max_selections` are carried
through.

Agreeing to the borrowing rules, a required boolean question:

```json
{
  "type": "boolean_question",
  "key": "agrees_to_rules",
  "label": "I agree to the borrowing rules of {{ context.library_name }}.",
  "required": true
}
```

`true` is `:ok`; `false` and no response are each `response.required`; and
`"yes"` is `response.invalid_shape`.

A choice question an author got wrong, and what admission says of it:

```json
{
  "type": "choice_question",
  "key": "pickup_branch",
  "label": "Where will you collect your card?",
  "select": "one",
  "max_selections": 1,
  "answer_options": [
    { "value": "riverside", "label": "Riverside" },
    { "value": "Hill Street", "label": "Hill Street" },
    { "value": "riverside", "label": "Riverside (east entrance)" }
  ]
}
```

`max_selections` under `select: "one"` is `document.invalid_selection_bounds`;
`Hill Street` is `document.invalid_option`, a value not matching the key
pattern; and the second `riverside` is `document.duplicate_option_value`. Each
names `pickup_branch` as its node.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". The Decision names the v1 types and says of the select types "those
types are not built in this version", and a document naming either type
answers `document.unknown_type`; this entry admits it. The schema step is also
a new refusal, the other mark the README names as sufficient: a choice question
carrying a wrong-typed `answer_options` is admitted today, with
`document.unknown_type`, and is not a document once the step lands.

### What is unchanged

Every existing type keeps its fields, its findings and its responses, finding
for finding; no message changes. A `text_question` carrying `answer_options`
is admitted with the field dropped and no finding, whatever the field holds.
`type` stays an open string in the schema, and the schema types nothing new on
any node but a choice question; its descriptions change only to name that
conditional. Renderers own `style` and everything else
about presentation. The vocabulary is the record's: `responses`, `context`,
`outcome`, `writes`, `nodes`, and a question owns its `answer_options`.

### What this does not decide

- Display nodes beyond `heading` and `text`, and formats beyond the
  package's `email`, `phone`, `pattern`, `integer` and `number`.
- A `condition` on an option, or any option field beyond `value` and `label`:
  a description, a preselected default, an option that opens a text field.
- Presentation beyond the hint: which widget a renderer draws, a hint for a
  boolean question, and how options are laid out.
- Whether a field a type or an option does not name should raise a finding;
  that stays open where the note above of 2026-09-17 left it.

---

Noted 2026-10-20, bead rd-6tc. The last bullet of the note above of 2026-09-26
names the private `admit_metadata/1` admitting a `metadata` written as `null`
as a thing the amendment of 2026-09-18, "a value of the wrong type in a field
the schema types is not a document", did not reach. It reaches it now: that
amendment's rule answers the call, and `priv/schemas/screen-document.schema.json`
already types `metadata` as an object and refuses `null`. `admit/1` answers
`nil` for a `metadata` that is there and is not an object, `null` included, and
a document that leaves `metadata` out is admitted with the empty map, as before.
The admission corpus carries the case, "Metadata written as null is not a
screen document". The decision was taken by the conductor under a standing
consent, 2026-10-19. The integer-1 `schema_version` comparison that note names
stays open and is not touched here.

---

## Amendment, 2026-10-20: a `schema_version` written with no fractional part is its integer, so `1.0` is version 1

Status: accepted (2026-10-20, riddler 0.4.0)

Recorded 2026-10-20, bead rd-047. The amendment above of 2026-09-18, "a value
of the wrong type in a field the schema types is not a document", left open
under "Two things this entry does not reach" whether a `schema_version` of
`1.0` is version 1; the note of 2026-09-26 records the comparison with the
integer 1 still standing, and the note of 2026-10-20 leaves it open. It was
ruled by the operator, 2026-10-19: `1.0` counts as 1, an integral number reads
as its integer in admission and resolution alike, and a version with a
fractional part is a finding at admission. Every cite below
of the package before this entry is read at
`2120b2c6e05e71762dde890291885b606955f54e`; the code half lands in the same
request and is cited by anchor.

### What the record now decides

**A `schema_version` with no fractional part is read as its integer.**
`Riddler.Screens.Document.admit/1` carries the envelope's `schema_version`
into the admitted struct through the private `integral/1` in
`lib/riddler/screens/document.ex`, which reads a number with no fractional
part as its integer and leaves every other value as it was written. A document
declaring `1.0` is admitted with a `schema_version` of `1`, `validate/1`
answers `{:ok, document}` for it where it raised
`document.invalid_schema_version` before, and `Riddler.Screens.resolve/2`
carries `1` onto the resolved document. A document declaring `2.0` is admitted
as `2` and still raises `document.invalid_schema_version`, its message naming
`2`. The struct's typespec narrows the field from `number() | nil` to
`integer() | nil`. The same helper reads a choice question's
`min_selections` and `max_selections`, which the amendment above of
2026-10-20 already admits as their integers, so the envelope and the node read
an integral number one way.

**A `schema_version` with a fractional part stays not a document.** The
ruling's "1.5 is an admit finding" is the refusal admission already gives:
`priv/schemas/screen-document.schema.json` types `schema_version` as
`integer`, and the private `of_type?/2` counts `1.5` as not one, so `admit/1`
answers `nil` for it under the amendment of 2026-09-18 above, as it did
before this entry. No answer for such a document changes.

The admission corpus carries both: "A schema version written as 1.0 is
version 1, and is admitted with no finding" and "A schema version with a
fractional part is not an integer, and is not a screen document".

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". A document declaring `1.0` was admitted and refused by `validate/1`
with `document.invalid_schema_version`; it now validates with no finding.
The second of the "Two things this entry does not reach" in the amendment of
2026-09-18 above is answered here, and the last bullet of the note of
2026-09-26 above describes the code before this entry.

### What is unchanged

The Decision's "`schema_version`, an integer, `1` in this version" stands; this
entry says only that `1.0` is that integer. The schema is not edited. An absent
`schema_version` is admitted as `nil` and raises nothing. A version that is
not a number is not a document, as before. A document declaring the integer
`1` or any other integer answers what it answered before, finding for finding
and message for message.

---

Noted 2026-10-20, bead rd-yv5. One note by addition, read against `main` at
`db77228`, with the code half that makes it true in the same request, cited by
anchor. The split was ruled by the operator, 2026-09-19. Nothing above is
changed; each paragraph below says what the text above means now.

**The message for a condition that compiles and was left undecided now says
what the evaluator answered, and only that.** The note above of 2026-09-18 for
bead rd-d9n names three things that leave a condition undecided and says the
`message` names which of them fired. The first of the three, a condition that
compiles and that the root leaves undecided, carried one sentence whatever the
evaluator answered, and the note above for bead rd-7ue records that sentence
character for character. The sentence now splits on the answer the evaluation
already gave, and no code reads the condition's references against the root
(`lib/riddler/screens/validation.ex`, the private `undecided/1`):

| What the evaluator answers | What the message says of the condition |
|---|---|
| an error naming a top-level name the root does not bind | it "reads a name the root this screen was validated with does not carry" |
| a decided value that is not a boolean | it "does not answer true or false" |
| an evaluation error, such as a division by zero or a function the evaluator does not know | it "fails to evaluate" |
| `:undefined`, a type mismatch, or any other error | it "could not be decided" |

The last row names no cause because each of its answers covers two:
`:undefined` comes back both for a key missing from a map the root holds and
for operands of types an operator does not compare, and a type mismatch comes
back both for a real type error and for a missing key under an operator that
wants a boolean. Every row keeps the rest of the sentence, ", so whether this
question was asked of the visitor is not established", and the place the
evaluator gave where it gave one. So the sentence the rd-7ue note quotes, for
`context.is_business == true` under a root carrying no `context`, now reads,
character for character:

> the condition "context.is_business == true" could not be decided, so whether this question was asked of the visitor is not established

and the test that note names pins the new text. Of the inputs the rd-d9n note
drove, `"is_business"` takes the first row, `"context.n + 1"` the second,
`"1 / 0 > 1"` and `"nosuch(1)"` the third, and `"context.is_business == true"`
and `"context.n > 'a'"` the fourth; the place each carries is the one that
note records. Each row is pinned in
`test/riddler/screens/validation_test.exs`, the describe block "what the
evaluator answered for a condition that compiles". The second and third causes
that note names, a condition that is not valid predicator and one that is not a
string, keep their sentences.

**Why a note and not an amendment.** `docs/adr/README.md` states the test: an
entry is an Amendment where "the rule stated above answers a call one way, and
this entry answers the same call another". This record names codes and fields
and never decides a sentence, which is what the rd-d9n note above says of its
own change to the same message. Every call answers the code
`response.undecidable`, the `field` `"condition"`, the `node_key` and the
`position` it answered before; no document is admitted or refused differently;
no finding is added or removed; and the corpus cases carrying this code, which
compare a finding by its code, field and node key, are unchanged. Only the
sentence moves.

---

Noted 2026-10-20. The amendments above headed "two choice node types,
`choice_question` on `answer_options` and `boolean_question`" and "a
`schema_version` written with no fractional part is its integer, so `1.0` is
version 1" move from `proposed` to `accepted`, each Status line flipped in
place and nothing else in them reworded. The flip was decided by the
conductor under a standing consent, 2026-10-20.

Both shipped in riddler 0.4.0, the commit tagged `v0.4.0` (`c4349b3`) and
published on Hex; the 0.4.0 changelog's `Added` section states the two types,
their codes and their checks, and its `Changed` section the reading of
`schema_version`. Both were re-verified at the tag, every cite re-located by
anchor there; `main` is that commit. What was read:

- The choice amendment said of itself that nothing it describes "is citable
  from `lib/` until they land". The code half is on `main`: `dc80c9e` and
  `977f1c7` for admission, resolution, the schema step and the corpus, and
  `14e83b1` for response validation. So its sentences on the package as it
  stood at `2842007` - that a document naming either type answers
  `document.unknown_type`, and that `@types` in
  `lib/riddler/screens/registry.ex` names neither - describe the code before
  that half; `@types` now names both, implemented by
  `Riddler.Screens.Type.ChoiceQuestion` and
  `Riddler.Screens.Type.BooleanQuestion`.
- `ChoiceQuestion.fields/0` requires `label`, `select` and `answer_options`
  and names `style`, `required`, `min_selections`, `max_selections` and
  `format`; `BooleanQuestion.fields/0` requires `label` and names `required`
  and `format`, so a `style` on a boolean question is dropped at admit. An
  option's `value` is held to `\A[a-z][a-z0-9_]*\z`, the key pattern anchored
  at the string's end.
- Each admit code in the amendment's table is raised where it says:
  `document.invalid_select`, `document.empty_answer_options`,
  `document.invalid_option`, `document.duplicate_option_value`,
  `document.invalid_selection_bounds`, `document.invalid_required` and
  `document.invalid_style` by `ChoiceQuestion.validate/1`;
  `document.missing_field` by the private `missing_findings/3`, and
  `document.invalid_template` for an option label by the private
  `option_template_findings/2`, in `lib/riddler/screens/document.ex`. Only
  `Riddler.Screens.Type.TextQuestion` raises `document.unknown_format`, so a
  `format` on either new type raises nothing.
- Admission keeps each option's `value` and `label` and nothing else (the
  private `admit_option/1`), answers `nil` for an `answer_options` that is not
  a list of objects or an option whose `value` or `label` is not a string, and
  reads a selection bound with no fractional part as its integer (the private
  `integral/1`). `priv/schemas/screen-document.schema.json` types
  `answer_options` under the conditional on `"choice_question"`, its node and
  root descriptions name that one conditional, and it has not changed since
  `dc80c9e`.
- Response validation runs the five checks in the amendment's order, at most
  one finding per question (the private `choice_findings/2` and
  `boolean_findings/2` in `lib/riddler/screens/validation.ex`);
  `@declaring_fields`, `checks/2` and the clause of `check/3` for an unknown
  name stand as cited. Resolution renders each option `label` beside
  `Riddler.Screens.Document.template_fields/0` and leaves each `value` as
  written (the private `render_options/3` in `lib/riddler/screens.ex`).
- The admission corpus case "A question carrying answer_options, the field
  reserved for the select question types, is admitted with no finding" and
  the test "does not carry answer_options, the field reserved for question
  types this version does not build" stand.
- The `schema_version` amendment's cites hold: `admit/1` reads the version
  through `integral/1`, the struct's typespec reads `integer() | nil`,
  `of_type?/2` counts `1.5` as no integer, the schema still types
  `schema_version` as `integer`, and the admission corpus carries both cases
  it names.
- Every worked example of both amendments was run at `c4349b3` and answers as
  written: the three choice questions and the boolean question, admitted,
  validated and resolved, and a `schema_version` of `1.0`, `2.0` and `1.5`.

The `document.unknown_type` message lists the types the registry knows, so
for a type it does not know the message now names the two new ones; that is
a finding for no existing type, and the 0.4.0 changelog states it. The notes
above that read either amendment stand under the acceptance.

---

## Amendment, 2026-11-16: a `secret_question` node type, validated on plaintext and sealed by the host before it is stored

Status: accepted (2026-11-19, riddler 0.5.0)

Recorded 2026-11-16, bead rd-9p7v. A secret question is the first response
this package must never echo: a library card PIN a visitor chooses, which a
host keeps only in a form its own key opens. That a host's sealer seals the
response at submit, that a Journey keeps only the opaque sealed string, that
a presented screen never sends it back, that no template or condition can read
it and that it stays out of diagnostics was ruled by the operator, 2026-11-15.
That a sealed string is an opaque handle the engine cannot open, and not a
secret value under the statifier_blocks rule quoted below, was ruled by the
operator, 2026-11-16. That a secret question takes neither a default nor a
prefill was ruled by the operator, 2026-11-16. That a secret question presents
whether a value is held and never a value was ruled by the operator,
2026-11-16. The seal function's name, its four arguments, the sealer's shape,
the sealed form, and that a held sealed value satisfies `required` and is
never re-validated were decided by the conductor under a standing consent,
2026-11-16. The rest - the fields beyond those rulings, the order of the
checks, the finding codes, the root a condition or a template reads, which
responses one call seals, and the refusals of the seal - is this entry's own,
written 2026-11-16 at `proposed`. Every cite below of the package as it stands
is read at `58225174feb322547e960e514e608ebc906dbac3`. The code half is
separate requests (bead rd-zoj6 for admission, resolution and response
validation; bead rd-8bst for the seal; bead rd-7rqx for the presented form).
Nothing below is citable from `lib/` until they land, so what they add is
described here, not cited.

### What the record now decides

**The node types gain `secret_question`.** A document naming it is refused
`document.unknown_type` by the package as it stands (the private
`node_findings/1` in `lib/riddler/screens/document.ex`, and the module
attribute `@types` in `lib/riddler/screens/registry.ex`, which does not name
it); once the code half lands it is admitted, with the findings below. It is a
question whose response is a line of text the visitor types and the host
stores only sealed. A secret question may stand wherever a question may,
a variant's candidate included.

**A `secret_question` carries `key` and `label`, and optionally `required`
and `help`.** It may carry a `condition`, as every node may.

- `label` is what the visitor is asked, a template in the ADR-0003 subset, as
  a text question's is.
- `required` is a boolean defaulting to false. What it asks of a response is
  under "Validation reads the plaintext" below.
- `help` is a line of guidance shown beside the question, a template in the
  subset, rendered as `label` is; a variable it wants and the root does not
  carry renders as the empty string and is reported in `missing_variables`
  under the question's key. The rule above that "`text`, `label` and
  `placeholder` are templates" now reads with a secret question's `help` beside
  them. This entry names `help` on the secret question only; whether the other
  question types carry it is not decided here.
- **A secret question carries neither `default` nor `prefill`.** Either would
  be a value the question starts from: a default is a literal the author writes
  into the document, and a prefill is a value read out of the host's `context`,
  and a secret is a value only the visitor supplies. A secret question that
  carries either is refused at admit, `document.secret_initial_value`, its
  `field` naming which; it is not dropped silently as another field the type
  does not name is, because the author has written a secret into the document,
  or asked the context for one, and is told so.

Any other field written on a secret question - a `placeholder`, a `format`, a
`pattern` - is a field the type does not name and is dropped at admit with no
finding, as the note above of 2026-09-17 for beads rd-gwn, rd-d8e, rd-xvv and
rd-xva decides ("A node field this version does not know is dropped at admit,
with no finding."). In particular no format is ever put to a secret response,
because a format check writes the response it refused into its finding's
`message` (the private `matching/4`, `phone/2` and `numeric/3` in
`lib/riddler/screens/validation.ex`).

**What a secret question's response is.** It is addressed
`responses.<key>` by the question's key, as every response is, and it is one
of four things:

| The response | What it is |
|---|---|
| absent, `null`, or a string of whitespace only | nothing answered |
| any other string | the plaintext the visitor typed, before the host seals it |
| an object whose one key is `"sealed"` and whose value is a string | the sealed form: a value is held |
| anything else | the wrong shape |

The sealed form is exactly `{"sealed": <string>}`: an object carrying any key
beside `"sealed"`, or a `"sealed"` that is not a string, is not the sealed form
and is the wrong shape. The string inside is the sealed string, and what it
holds is the host's; nothing in this package reads it, compares it or opens it.

**Validation reads the plaintext.** `Riddler.Screens.validate_screen/3` and
`/4` check a secret question on the resolved screen as they check every other
question there, and raise at most one finding for it, the first of these that
applies:

1. The sealed form: nothing is checked and nothing is raised. A held sealed
   value satisfies `required`, and it is never re-validated: it was validated
   as plaintext before it was sealed, and nothing here could open it to check
   it again.
2. Nothing answered: a required secret question answers `response.required`;
   one that is not required answers nothing.
3. A plaintext string: nothing further is checked. The question declares no
   format, so there is nothing a non-blank string can fail.
4. The wrong shape: `response.invalid_shape`, its `field` `"type"`.

A secret question a condition hid is not on the resolved screen, so it is not
checked and its response is not read, as the amendment above headed "the
screen validated is the screen shown" decides for every question. A button
declaring `validates` as `false` opts a screen carrying a secret question out
exactly as it does any other.

**The seal is a function the host calls with its sealer, between validation
and the engine.**

```elixir
Riddler.Screens.seal_secrets(document, screen_key, responses, sealer)
```

It takes an admitted document, a screen key, the responses the host is about
to hand its engine (a string-keyed map, the `"responses"` half of a root, not
the root), and `sealer`, a function of one argument the host passes in this
call. The sealer takes one plaintext string and answers `{:ok, sealed}` with
`sealed` a string, or `{:error, reason}`. `seal_secrets/4` is pure apart from
the sealer: it consults no store, keeps nothing between calls, and applies the
sealer only inside the call it was passed to. The sealer is an argument, not a
behaviour a host implements, not a callback registered anywhere, and not
stored. ADR-0005's Decision 1 says of `Riddler.Journey` that "There is no
behaviour for a host to implement and no callback this package calls"; that
stays true of `Riddler.Journey`, which gains nothing here, and the seal lives
in `Riddler.Screens` beside the functions a host already calls with a document
and a screen key.

The call site is the host's, because this package has no stepper and moves no
Journey from one screen to the next (ADR-0005, Decision 6, "What this
package does not own", its bullet "The stepper"). The order is the
contract: a host that receives a submit validates the screen against a root
holding the plaintext, and only on `:ok` calls
`seal_secrets/4` and hands the answer to its engine. The engine, the Journey's
stored root and everything downstream of them see the sealed form and never
the plaintext.

What one call does, in order:

- **Which questions it seals.** Every secret question the named screen
  declares, a variant's candidates included, whatever its condition: the
  function takes no `context` and reads no condition. A secret question
  another screen declares is not sealed by this call; a response to one that
  is a plaintext string or the wrong shape is refused,
  `response.unsealed_secret`, because sealing it here would make it held
  without the validation of the screen it belongs to, and passing it on would
  hand the engine a plaintext. A response to one that is absent, nothing
  answered or the sealed form is left as it is.
- **What it leaves alone.** A response that is absent stays absent. A
  response that is nothing answered (`null`, or a string of whitespace only)
  is left as written: it carries no secret, and sealing it would make an empty
  answer held, which satisfies `required`. A response already in the sealed
  form is left as it is, and the sealer is not called for it. Every response
  that is not a secret question's is untouched, key for key.
- **The refusals that need no sealer come first.** A response to one of the
  screen's secret questions that is the wrong shape is refused,
  `response.invalid_shape`, its `field` `"type"`, as validation refuses it;
  with `response.unsealed_secret` above, these are found across the whole call
  before the sealer is first applied, and where there is any the answer is
  `{:error, findings}`, every one in document order, and the sealer is never
  called.
- **The seal.** Each remaining plaintext is passed to the sealer, one call per
  question, in document order. An answer of `{:ok, sealed}` with `sealed` a
  string replaces the plaintext with `{"sealed" => sealed}`. Any other answer
  - `{:error, reason}`, or an `{:ok, _}` whose value is not a string, or
  anything else - stops the call at that question: the answer is
  `{:error, [finding]}` with the one finding `response.seal_failed`, its
  `field` `"sealed"`, and no partly sealed map is answered. A sealer that
  raises raises through this call; nothing here rescues it.
- **The answer.** `{:ok, responses}`, the map with each plaintext replaced by
  its sealed form; `{:error, findings}` as above; or
  `{:error, :no_such_screen}` for a screen key the document does not declare,
  the answer `Riddler.Screens.resolve_screen/3` gives for one.

The sealer's `reason` is never carried onto a finding or into a message:
it is the host's own term from the host's own function, it may hold the
plaintext, and a host that wants it has it already. A refusal answers a list,
as every other refusal in this package does (`Riddler.Finding`'s moduledoc:
"Refusals return a list of findings rather than the first one"); the one
refusal that stops at its first finding is the sealer's, because a sealer may
be costly or reach a key service, and a call that has failed once has no
reason to apply it again.

**No template, condition or write reads a secret question's response.** Two
rules, one at admit and one at resolve, and the second is what holds when the
first is skipped.

- **At admit.** A template field or a condition anywhere in the document that
  names `responses.<key>` for a secret question's key, or a path under it, is
  refused, `document.secret_reference`. So is a button's `writes` entry
  addressing that response or a path under it: a constant written there would
  put an author's plaintext where a sealed value belongs. The finding's
  `node_key` is the key of the node carrying the reference, its `field` the
  field that carries it (`"condition"`, `"writes"`, or the template field), and
  its message names the secret question's key, which is not a secret. A
  template names a path wherever it writes one: an output, a tag's operand, a
  filter's argument. A secret question's own `label`, `help` or `condition`
  naming its own response is refused the same way.
- **At resolve.** The root a condition and a template read carries no response
  for any secret question the document declares, on any screen: each such
  response is removed from that root's `"responses"` before any condition is
  evaluated or any template rendered, by `Riddler.Screens.resolve/2`,
  `resolve_screen/3` and every function that resolves through them. A template
  that reaches a secret's response by a way the admit rule does not name - a
  `for` over `responses` whole, an index computed at render - finds nothing
  there; a template naming one in a document no one validated renders the
  empty string and is reported in `missing_variables` by the variable's name,
  and a condition naming one is undecidable, hidden and reported, as for any
  variable the root does not carry. Response validation reads the secret
  question's own response from the root the host passed, as it reads every
  question's; it is the root a condition or a template reads that loses it.

**A presented secret question carries `held` and never a value.** A resolved
secret question is the question with no `condition`, its `label` and `help`
rendered, its `required` where it declares one, and one field resolution adds,
`held`: `true` where the root's response for the question is the sealed form,
and `false` otherwise - absent, nothing answered, a plaintext or the wrong
shape. Whatever a later entry decides a question node presents of a held
response, a secret question carries no `value`, never its plaintext and never
its sealed string. `Riddler.Journey.present/3` answers a screen in the data
form of what `Riddler.Screens.resolve_screen/3` answers (its private
`screen_data/2` in `lib/riddler/journey.ex`), so the presented node carries
`"held"` and nothing more of the response.

**No finding, diagnostic or message carries the value.** This binds every
function in the package: admission and document validation, which never see a
response; resolution and presentation, whose nodes carry `held` and whose
diagnostics carry a template variable's name or a condition's source and never
a value the root holds; response validation, whose secret question findings
name the question by its rendered `label` or its key and nothing of the
response; and the seal, whose findings name the question and never the
plaintext, the sealer's reason or the sealed string. The sealed string leaves
this package in one place only, the `{:ok, responses}` answer of
`seal_secrets/4`. Nothing in `lib/` logs or emits telemetry (no file under
`lib/`, and not `mix.exs`, names `Logger` or telemetry), and the code half
adds neither.

**A sealed string is an opaque handle, not a secret value under
statifier_blocks' rule.** statifier_blocks' ADR-0002 (`sb-ADR-0002`), in its
amendment headed "Amendment (2026-08-29): decision 7, an optional
`sensitive?` key, and the secrets rule behind it", states the rule that
"credentials, API keys and other secrets never enter a chart datamodel", and
that "The datamodel carries the identifier; it never carries the value." A
Journey's stored root, and any datamodel a host's workflow engine builds from
it, carries a secret question's response only in the sealed form. The sealed
string is a handle the engine cannot open: the key that opens it is the host's
sealer's, and it is never in the document, the root, a response or anything
this package answers. So the sealed string is not a secret value under that
rule, as the identifier that rule prescribes is not, and a datamodel holding
one is not a datamodel holding a secret. The plaintext is under that rule: it
exists between a visitor's submit and the host's call to `seal_secrets/4`, and
a host that hands it to its engine before that call breaks the rule. This
entry writes nothing in statifier_blocks; the rule and its compiler refusal
are that repository's.

**The finding codes.** Every finding below carries the question's key, or the
key of the node carrying a reference, as its `node_key`, and a `field` naming
what it is about. The messages are the code half's, in the register of the
existing findings, and the enumeration stays the code half's tests' as the
Decision delegates it; this table names the codes.

| Code | Raised by | Raised for | Reused or new |
|---|---|---|---|
| `document.missing_field` | `validate/1` | a secret question without `label` | reused, its meaning unchanged |
| `document.invalid_required` | `validate/1` | a secret question's `required` that is there and is not a boolean | reused |
| `document.invalid_template` | `validate/1` | a `help` holding a construct outside the template subset | reused: a template field holding such a construct, which `help` now is |
| `document.secret_initial_value` | `validate/1` | a secret question carrying `default` or `prefill`, its `field` naming which | new |
| `document.secret_reference` | `validate/1` | a template, condition or `writes` entry naming a secret question's response or a path under it | new |
| `response.required` | `validate_screen/3,4` | nothing answered on a required secret question | reused |
| `response.invalid_shape` | `validate_screen/3,4`, `seal_secrets/4` | a secret question's response of the wrong shape, its `field` `"type"` | reused |
| `response.unsealed_secret` | `seal_secrets/4` | a plaintext or wrong-shaped response to a secret question the named screen does not declare | new |
| `response.seal_failed` | `seal_secrets/4` | a sealer answer that is not `{:ok, string}`, its `field` `"sealed"` | new |

The corpus carries the seal under a capability of its own, `screens.seal_secrets`,
by the convention every existing capability follows (`corpus/screens/` holds
one file per function, each named for it); a case states the responses and
what the runner's fixed test sealer answers, so a second runtime supplies the
same sealer.

### Typespecs

A contract for the code half, as the record's own typespecs are. An admitted
secret question is atom-keyed, as an admitted node is.

```elixir
# :type is "secret_question".
@type secret_question :: %{
        :type => String.t(),
        :key => String.t(),
        optional(:condition) => String.t(),
        :label => String.t(),
        optional(:required) => boolean(),
        optional(:help) => String.t()
      }

# The resolved node: no :condition, :label and :help rendered, and :held.
@type resolved_secret_question :: %{
        :type => String.t(),
        :key => String.t(),
        :label => String.t(),
        optional(:required) => boolean(),
        optional(:help) => String.t(),
        :held => boolean()
      }

# What responses.<key> holds: nothing answered, the plaintext before the
# seal, or the sealed form, which is exactly %{"sealed" => handle}.
@type sealed :: %{required(String.t()) => String.t()}
@type secret_response :: nil | String.t() | sealed()

@type sealer :: (String.t() -> {:ok, String.t()} | {:error, term()})

@spec seal_secrets(Riddler.Screens.Document.t(), term(), map(), sealer()) ::
        {:ok, map()} | {:error, [Riddler.Finding.t()]} | {:error, :no_such_screen}
```

### Worked examples

These are from patron registration, a visitor becoming a library patron
through a few screens, the example world the repository names for new
teaching text. `EXAMPLE-PIN` and `EXAMPLE-SEALED-HANDLE` are placeholders: no
real PIN and no real sealed string appears in this record.

A screen asking for a library card PIN:

```json
{
  "key": "card_pin",
  "title": "Protect your card",
  "nodes": [
    {
      "type": "secret_question",
      "key": "library_pin",
      "label": "Choose a PIN for your library card, {{ responses.first_name }}",
      "help": "You will type it at the self-checkout at {{ context.branch_name }}.",
      "required": true
    },
    {
      "type": "button",
      "key": "pin_next",
      "label": "Continue",
      "outcome": "pin_chosen"
    }
  ]
}
```

Validated with `validate_screen(document, "card_pin", root)`, where the root's
`"responses"` holds `"first_name": "Ada"` and `library_pin` holds:

- `"EXAMPLE-PIN"`: `:ok`.
- nothing, `null` or `"   "`: `response.required`, on `library_pin`, its
  message naming the question by its rendered label and nothing else.
- `{"sealed": "EXAMPLE-SEALED-HANDLE"}`: `:ok`, a held value.
- `["EXAMPLE-PIN"]`, or `{"sealed": "EXAMPLE-SEALED-HANDLE", "pin": "EXAMPLE-PIN"}`:
  `response.invalid_shape`, with `field` `"type"`.

Sealed after that `:ok`, with a sealer the host writes over its own key:

```elixir
sealer = fn plaintext -> Library.Vault.seal(plaintext) end

Riddler.Screens.seal_secrets(
  document,
  "card_pin",
  %{"first_name" => "Ada", "library_pin" => "EXAMPLE-PIN"},
  sealer
)
#=> {:ok,
#=>  %{
#=>    "first_name" => "Ada",
#=>    "library_pin" => %{"sealed" => "EXAMPLE-SEALED-HANDLE"}
#=>  }}
```

The same call with a sealer answering `{:error, :key_unavailable}` answers
`{:error, [finding]}`, the finding `response.seal_failed` on `library_pin`
with `field` `"sealed"`; its message names the question and carries neither
`EXAMPLE-PIN` nor `:key_unavailable`.

Presented with `Riddler.Journey.present(document, {:screen, "card_pin"}, root)`
against a root whose `context.branch_name` is `Riverside` and whose
`library_pin` is the sealed form above, the question node reads:

```json
{
  "type": "secret_question",
  "key": "library_pin",
  "label": "Choose a PIN for your library card, Ada",
  "help": "You will type it at the self-checkout at Riverside.",
  "required": true,
  "held": true
}
```

The same root with no `library_pin` presents `"held": false`; so does a root
holding `"EXAMPLE-PIN"` in plaintext, and the node carries that plaintext
nowhere.

Three things an author might write, and what admission says of each:

```json
[
  {
    "type": "text",
    "key": "pin_echo",
    "text": "Your PIN is {{ responses.library_pin }}."
  },
  {
    "type": "text",
    "key": "pin_thanks",
    "condition": "responses.library_pin != ''",
    "text": "Your card is protected."
  },
  {
    "type": "secret_question",
    "key": "library_pin",
    "label": "Choose a PIN",
    "default": "EXAMPLE-PIN"
  }
]
```

`pin_echo` is `document.secret_reference` with `field` `"text"`, and
`pin_thanks` is the same code with `field` `"condition"`; each names
`library_pin` in its message. The question itself is
`document.secret_initial_value` with `field` `"default"`. A host that resolved
this document without validating it would see `pin_echo` render
`"Your PIN is ."` with `responses.library_pin` in `missing_variables`, and
`pin_thanks` hidden and reported in `undecidable_conditions`.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". A document naming `secret_question` answers `document.unknown_type`
today; this entry admits it. It also adds refusals, the other mark the README
names as sufficient: a document carrying a secret question whose response a
template, a condition or a write names is refused, and `seal_secrets/4` refuses
the responses it cannot seal.

### What is unchanged

Every existing type keeps its fields, its findings and its responses, finding
for finding; no message changes. A document carrying no secret question is
admitted, resolved, validated and presented exactly as before: the root a
condition and a template read loses only the responses of secret questions, and
there are none. `Riddler.Journey` gains no function and no argument. `type`
stays an open string in the schema. The vocabulary is the record's:
`responses`, `context`, `outcome`, `writes`, `nodes`, and a question owns its
`answer_options`.

### What this does not decide

- How a renderer draws a secret question - a masked field, a numeric keypad -
  and what a client that does not know the type does with it.
- A format, a length or a pattern for a secret response, and a second field
  that asks the visitor to type it again.
- A condition or a template on whether a secret is held, rather than on its
  value.
- How a host's sealer is keyed, how a key is rotated, and when a held value is
  overwritten once the host has used it; those are the host's.
- Whether other question types carry `help`, and what a question node presents
  of a held response other than `held`.

---

## Amendment, 2026-11-18: a question's `default`, `prefill`, `help`, `messages` and `answer_options_from`, its presented `value`, and a finding's `author_message`

Status: accepted (2026-11-19, riddler 0.5.0)

Recorded 2026-11-18, bead rd-l0j9. Five question fields an author or a host
needs for a real signup form, and the two things they add to what this
package answers: a `value` on a resolved question node, and an
`author_message` on a finding. That a question takes both a `default` and a
`prefill`, that a default is a literal the author writes and a prefill a
context path read when the screen is presented, that a response the root
holds wins, then the prefill, then the default, and that a secret question
takes neither was ruled by the operator, 2026-11-16. That a choice question
names a context path for its options, that authored `answer_options` and a
context path are exclusive, and that a response is validated against the set
resolved at submit was ruled by the operator, 2026-11-16. That an author's
messages are keyed by finding code, plain strings in one language, with the
renderer's own text the fallback and no locale map until an i18n design was
ruled by the operator, 2026-11-16. That a question node carries `value` when a
response the root holds, a prefill or a default yields one, that it is set
when the screen is resolved, and that a secret question never carries it was
ruled by the operator, 2026-11-16. The field spellings `default`, `prefill`,
`help`, `messages` and `answer_options_from`, that a path is dotted under
`context` with key-shaped segments, that a message keyed by a code the
question cannot raise is an admit finding, and that an author's message rides
a new optional finding field `author_message` while `message` stays this
package's own text were decided by the conductor under a standing consent,
2026-11-16. The rest - the shape a default is held to, the written form of a
path, what a path that reaches nothing yields, which codes each question type
may key, the finding codes, what the resolved node carries and drops, and the
finding's wire form - is this entry's own, written 2026-11-18 at `proposed`.

Every cite below of the package as it stands is read at
`afe05a8184954796e5a59a5897849941379d4db6`. The code half is separate requests
(bead rd-yad9 for `default`, `prefill` and the presented `value`; rd-avn0 for
`help`; rd-0vra for `messages` and `author_message`; rd-dsy3 for
`answer_options_from`; rd-n68t for the corpus cases). Nothing below is
citable from `lib/` until they land, so what they add is described here, not
cited.

### What the record now decides

**Each question type gains fields, and this table is the whole of it.** The
question types are `text_question`, `choice_question`, `boolean_question`
and `secret_question` (the amendment above headed "Amendment, 2026-11-16: a
`secret_question` node type, validated on plaintext and sealed by the host
before it is stored"). That amendment's admission, resolution and response
validation are in the package at `afe05a8` (the module
`Riddler.Screens.Type.SecretQuestion`, and the private `secret_findings/2` in
`lib/riddler/screens/validation.ex`); its seal and its presented form are
separate requests still to land. Every field below is optional.

| Type | `default` | `prefill` | `help` | `messages` may key | `answer_options_from` |
|---|---|---|---|---|---|
| `text_question` | a string | a context path | a template | `response.required`, `response.format`, `response.out_of_range` | not named |
| `choice_question`, `select` `"one"` | a string that is one authored option's `value` | a context path | a template | `response.required`, `response.invalid_shape`, `response.not_an_option`, `response.out_of_range` | a context path |
| `choice_question`, `select` `"many"` | a list of distinct strings, each one authored option's `value` | a context path | a template | as for `"one"` | a context path |
| `boolean_question` | `true` or `false` | a context path | a template | `response.required`, `response.invalid_shape` | not named |
| `secret_question` | refused, as that amendment decides | refused, as that amendment decides | a template, as that amendment decides | `response.required`, `response.invalid_shape` | not named |

A field the table says a type does not name is dropped at admit with no
finding, as the note above of 2026-09-17 for beads rd-gwn, rd-d8e, rd-xvv and
rd-xva decides ("A node field this version does not know is dropped at admit,
with no finding."). The screen document schema types none of these fields, so
a value of the wrong JSON type in one of them is a finding against an admitted
document, never an `admit/1` of `nil`: the schema's own description says
"schema-valid means admitted" (`priv/schemas/screen-document.schema.json` at
`afe05a8`), and that stays true.

**`default` is a literal the author writes, of the question's response
shape.** The shape is the one response validation reads for the type
(`Riddler.Screens.Validation`, at `afe05a8`, its private `choice_findings/2`
and `boolean_findings/2`, and the `Riddler.Screens.Type.TextQuestion`
moduledoc's "A question a visitor answers with a line of text"): a string for
a text question; one string for a choice question under `"one"` and a list of
distinct strings under `"many"`, every value one that an option in the
question's own `answer_options` carries; `true` or `false` for a boolean
question. A default of another shape, or naming a value no authored option
carries, is refused at admit, `document.invalid_default`, its `field`
`"default"`. So a choice question that takes its options from
`answer_options_from` has no authored option for a default to be, and a
default on it is refused the same way. A default is held to its shape and,
on a choice question, to the authored options, and to nothing else at admit:
it is not put to the question's `format` or `pattern`, and a list default is
not put to `min_selections` or `max_selections`. Like any value a visitor
sends back, it meets those checks when it is submitted as a response. Where a
choice question's `select` is neither `"one"` nor `"many"` no shape can be
read, the document is already refused `document.invalid_select`, and the
default is not checked. A number is not a text question's default: a text
question whose format is `integer` writes its default as a string, `"2"`.

**`prefill` is a path under `context`, read when the screen is resolved.**
It is written as a string of dotted segments whose first is `context` and
which carries at least one more, each after the first in the key shape
`[a-z][a-z0-9_]*`: `"context.patron.email"`. A prefill that is not a string,
does not start at `context`, names `context` alone, or carries a segment
outside the key shape is refused at admit, `document.invalid_context_path`,
its `field` `"prefill"`. The path is read only when the screen is resolved,
by walking the root's `"context"` one string key at a time; it is not a
template and not a condition, and admission reads no context.

**The presented `value`: a response the root holds, then the prefill, then
the default.** Resolution sets `value` on a resolved question node from the
first of these that yields one, and a node none of them yields one for
carries no `value` key at all:

1. **A response the root holds.** `responses.<key>` is there and is not
   `null`: it is the value, as written, whatever its shape. A response the
   visitor submitted and validation refused is the one that yields here,
   so a screen shown again after a refusal shows what the visitor typed.
2. **The prefill.** The path reaches a value in the root's `"context"`, and
   that value is one this question's `default` could be: of its response
   shape, and on a choice question every value among the options the
   question resolves to (below). A path that reaches nothing, passes through
   a value that is not an object, or reaches a value that fails that test
   yields nothing, and the next step applies. This is reported nowhere: the
   diagnostics gain no entry for a prefill.
3. **The default.** Put to the same test against the options the question
   resolves to, so that a host that resolves a document no one validated
   never presents a default of the wrong shape; one that fails it yields
   nothing.

`value` is presentation and nothing more. Response validation
(`Riddler.Screens.validate_screen/3` and `/4`) reads the responses the root
holds, as it does today, and never a `value`: a default or a prefill the
visitor did not send back is not a response, so a required question showing a
default and submitted with nothing answers `response.required`. No template,
condition or write reads a `value`; `responses.<key>` stays the only way to
name what a visitor submitted. `Riddler.Journey.present/3` answers a screen in
the data form of what `Riddler.Screens.resolve_screen/3` answers (its private
`screen_data/2` in `lib/riddler/journey.ex` at `afe05a8`), so the presented
node carries `"value"` exactly where the resolved node carries `value`; that
is where ADR-0005's amendment, at `proposed`, headed "Amendment, 2026-11-18:
the presented answer, the submit and a finding as a published wire contract"
admits it ("A question node may carry a `"value"`."). A resolved
`secret_question` carries `held` and never `value`, as the secret question
amendment above decides under "A presented secret question carries `held` and
never a value"; nothing here changes that. Its refusal of a `default` or
`prefill` on a secret question, `document.secret_initial_value`, stands as
written there, and a secret question carrying either raises that finding and
none of the findings below for it.

**`help` is a template field on every question type.** It is a line of
guidance shown beside the question, a template in the ADR-0003 subset,
rendered at resolve as `label` is; a variable it wants and the root does not
carry renders as the empty string and is reported in `missing_variables` under
the question's key. A `help` holding a construct outside the subset, or that is
not a string, is `document.invalid_template`, as for any template field. The
rule of the Decision that "`text`, `label` and `placeholder` are templates in
the ADR-0003 subset" now reads with every question's `help` beside them; the
secret question amendment above gave `help` to that type alone and left the
others open, and this entry gives it to the other three on the same terms.

**`messages` maps a finding code the type can raise to a plain string.** It
is a JSON object. Each key is a code `validate_screen/3,4` can raise on a
response to a question of that type, as the table above lists them per type
(the codes raised in `Riddler.Screens.Validation` at `afe05a8`, a secret
question's in its private `secret_findings/2`); each value is
a plain string in one language, not a template: it is rendered by nothing and
interpolates nothing. Admission keeps the object string-keyed, as it keeps
`metadata`. `response.undecidable` is not among the keys for any
type, because it is about a node's condition, not about a response; nor are
the codes `seal_secrets/4` raises, which are refusals of the host's call and
not of a visitor's response. A `messages` that is not an object, or a value in
it that is not a string, is refused at admit, `document.invalid_messages`,
its `field` `"messages"`. A key that is not a code the type can raise is
refused at admit, `document.unknown_message_code`, its `field` `"messages"`,
its message naming the key. Which codes a type can raise is per type, not per
question: a text question with no `format` may still key `response.format`.
There is no locale map: one string per code, in the language the author
writes the document in. The secret question amendment above names the fields
that type carries and drops any other; `messages` is added to them here, with
the two codes the table gives, and an author's message carries no response,
so the rule that no finding carries a secret's value is untouched.

**A finding gains `author_message`.** `Riddler.Finding` gains a sixth field,
`author_message`, a string or `nil`, `nil` unless set. It is set on exactly
one kind of finding: one `validate_screen/3,4` raises on a question's
response, where that question's `messages` carries the finding's code; it
is then that string, as written. Every other finding - every `document.*`
finding, `response.undecidable`, the `seal_secrets/4` refusals, and a
response finding on a question whose `messages` does not carry its code -
carries `nil`. `message` is unchanged by this: it stays this package's own
engineering sentence, in the register of the existing findings, and an
author's message never replaces it. Where a finding is shown to a visitor,
the text is `author_message` where it is a string and the renderer's own text
otherwise, as ruled above; this package renders nothing.

On the wire a finding is its struct's data form, every key present, as
ADR-0005's amendment cited above decides under "A finding's wire form is its
struct's data form"; that entry lists five keys and says `Riddler.Finding`
"gains no field", which is about that entry's own work. From the release
whose code adds the field, the form carries a sixth key, `"author_message"`,
a string or `null`. A client built to that entry's finding schema meets a key
it does not name, which that entry's "No schema forbids a key it does not
name" lets through, and the finding schema of the release that adds the field
names it. The corpus keeps comparing a finding by `"code"`, `"field"` and
`"node_key"` (`encode_findings/1` in `lib/riddler/corpus.ex` at `afe05a8`).

**`answer_options_from` names a context path for a choice question's
options.** It is a path in the form `prefill` takes, and a malformed one is
`document.invalid_context_path`, its `field` `"answer_options_from"`. A
choice question carries `answer_options` or `answer_options_from`, exactly
one:

- Both is refused at admit, `document.conflicting_options`, its `field`
  `"answer_options_from"`.
- Neither is refused as a choice question without `answer_options` is
  refused today, `document.missing_field`, its `field` `"answer_options"`,
  so the code and the field a 0.4.0 document met are the ones it still meets.
- `answer_options` stays required on a choice question that does not carry
  `answer_options_from`, with every check the amendment above headed
  "Amendment, 2026-10-20: two choice node types, `choice_question` on
  `answer_options` and `boolean_question`" gives it; on one that does, the
  checks of the authored options do not apply, and `min_selections` and
  `max_selections` are not compared with the number of options at admit,
  there being none to count.

The options are read when the screen is resolved, from the root's
`"context"` at the path. They are the options only when the path reaches a
list each of whose entries is an object carrying a `"value"`, a string in the
key shape `[a-z][a-z0-9_]*`, and a `"label"`, a string, with no `"value"`
carried twice; any other key an entry carries is not read. The resolved node
carries them as `answer_options`, each option its `value` and `label` and
nothing else, in the order the list gives them. Their labels are the host's
data and are used as written: they are not templates and are not rendered. A
path that reaches nothing, or a value that is not such a list, resolves the
question with no options, `answer_options` an empty list, and is reported in
`missing_variables` under the question's key, its `variable` the path as
written; an empty list at the path is a question with no options and is not
reported.

A response to such a question is validated against the options the question
resolves to when the host calls `validate_screen/3,4`, which resolves the
screen against the root the host passes it at submit (the amendment above
headed "the screen validated is the screen shown"). A value the context held
when the screen was presented and no longer holds at submit is
`response.not_an_option`, as for any value no option carries.

**What the resolved node carries.** A resolved question node carries
`help`, rendered, and `messages`, as written, where the question declares
them; `value` as above; and `answer_options`, the authored options with
their labels rendered or the options read from context. It carries no
`default`, no `prefill` and no `answer_options_from`: resolution consumes
them into `value` and `answer_options`, and a node that is present is a node
that is shown, as the Decision's "A resolved screen is the same shape as the
screen it came from" says of `condition`.

**The finding codes.** Every finding below carries the question's key as its
`node_key`. The messages are the code half's, in the register of the existing
findings, and the enumeration stays the code half's tests' as the Decision
delegates it; this table names the codes.

| Code | Raised by | Raised for | Reused or new |
|---|---|---|---|
| `document.invalid_default` | `validate/1` | a `default` not of the question's response shape, or naming a value no authored option carries, its `field` `"default"` | new |
| `document.invalid_context_path` | `validate/1` | a `prefill` or `answer_options_from` that is not a string of dotted key-shaped segments under `context`, its `field` naming which | new |
| `document.invalid_messages` | `validate/1` | a `messages` that is not an object, or a value in it that is not a string | new |
| `document.unknown_message_code` | `validate/1` | a `messages` key that is not a code the question's type can raise | new |
| `document.conflicting_options` | `validate/1` | a choice question carrying both `answer_options` and `answer_options_from` | new |
| `document.missing_field` | `validate/1` | a choice question carrying neither | reused, its meaning unchanged |
| `document.invalid_template` | `validate/1` | a `help` holding a construct outside the template subset, or that is not a string | reused |
| `document.secret_initial_value` | `validate/1` | a secret question carrying `default` or `prefill` | reused from the secret question amendment above, unchanged |

### Typespecs

A contract for the code half, as the record's own typespecs are. An admitted
question node is atom-keyed, as an admitted node is; these are the fields this
entry adds beside the ones its type already names.

```elixir
# On text_question, choice_question and boolean_question:
@type question_fields :: %{
        optional(:default) => String.t() | [String.t()] | boolean(),
        optional(:prefill) => String.t(),
        optional(:help) => String.t(),
        optional(:messages) => %{optional(String.t()) => String.t()}
      }

# On choice_question only, in place of :answer_options:
@type options_from :: %{optional(:answer_options_from) => String.t()}

# Added by resolution to a resolved question node other than a secret
# question's, where a response, a prefill or a default yields one; the
# value is as the root or the document gives it.
@type presented_value :: %{optional(:value) => term()}

# Riddler.Finding gains one field.
@type t :: %Riddler.Finding{
        code: String.t(),
        message: String.t(),
        field: String.t() | nil,
        node_key: String.t() | nil,
        position: position() | nil,
        author_message: String.t() | nil
      }
```

### Worked examples

These are from patron registration, a visitor becoming a library patron
through a few screens, the example world the repository names for new
teaching text. `ada@example.com` is a placeholder address.

A screen asking for the details a patron's card needs:

```json
{
  "key": "patron_details",
  "title": "Get your library card",
  "nodes": [
    {
      "type": "text_question",
      "key": "reminder_email",
      "label": "Email for due-date reminders",
      "help": "We write to you here three days before a loan is due.",
      "format": "email",
      "required": true,
      "prefill": "context.patron.email",
      "messages": {
        "response.format": "That does not look like an email address.",
        "response.required": "We need an email address to send reminders."
      }
    },
    {
      "type": "choice_question",
      "key": "card_type",
      "label": "Which library card would you like?",
      "select": "one",
      "answer_options": [
        {"value": "adult", "label": "Adult card"},
        {"value": "child", "label": "Child card"}
      ],
      "default": "adult"
    },
    {
      "type": "choice_question",
      "key": "pickup_branch",
      "label": "Where will you collect your card?",
      "select": "one",
      "required": true,
      "answer_options_from": "context.branches",
      "prefill": "context.patron.home_branch"
    },
    {
      "type": "boolean_question",
      "key": "large_print",
      "label": "Send me notices in large print",
      "default": false
    },
    {
      "type": "button",
      "key": "details_next",
      "label": "Continue",
      "outcome": "details_submitted"
    }
  ]
}
```

Resolved with `resolve_screen(document, "patron_details", root)` against a
root whose `"responses"` is empty and whose `"context"` is:

```json
{
  "patron": {"email": "ada@example.com", "home_branch": "riverside"},
  "branches": [
    {"value": "riverside", "label": "Riverside"},
    {"value": "hillcrest", "label": "Hillcrest"}
  ]
}
```

the four questions carry `value` `"ada@example.com"` (the prefill),
`"adult"` (the default), `"riverside"` (the prefill, which is among the
resolved options) and `false` (the default). `pickup_branch` carries
`answer_options` `[{value: "riverside", label: "Riverside"}, {value:
"hillcrest", label: "Hillcrest"}]` and no `answer_options_from`; no node
carries `default`, `prefill` or `answer_options_from`. Presented with
`Riddler.Journey.present(document, {:screen, "patron_details"}, root)`, the
first question node reads:

```json
{
  "type": "text_question",
  "key": "reminder_email",
  "label": "Email for due-date reminders",
  "help": "We write to you here three days before a loan is due.",
  "format": "email",
  "required": true,
  "messages": {
    "response.format": "That does not look like an email address.",
    "response.required": "We need an email address to send reminders."
  },
  "value": "ada@example.com"
}
```

The same root with `"responses"` holding `"card_type": "child"` presents
`card_type` with `value` `"child"`: the response the root holds wins over the
default. A root whose `context.patron.home_branch` is `"eastgate"`, which the
branches list does not carry, presents `pickup_branch` with no `value`, and
reports nothing. A root with no `branches` resolves `pickup_branch` with
`answer_options` `[]` and reports `%{key: "pickup_branch", variable:
"context.branches"}` in `missing_variables`.

Validated with `validate_screen(document, "patron_details", root)` where the
root's `"responses"` holds `"reminder_email": "ada-at-example"`, `card_type`
`"adult"` and `pickup_branch` `"riverside"`: one finding, `response.format`
on `reminder_email`, its `message` this package's own sentence as today and
its `author_message` `"That does not look like an email address."`. The same
root with `pickup_branch` `"eastgate"` adds `response.not_an_option` on
`pickup_branch`, its `author_message` `nil`, because that question's
`messages` keys nothing. A root carrying no `reminder_email` answers
`response.required` on it, its `author_message` that question's message for
the code: the prefill presented a value, and the visitor did not send it
back.

Things an author might write, and what admission says of each:

```json
[
  {
    "type": "choice_question",
    "key": "card_type",
    "label": "Which library card would you like?",
    "select": "one",
    "answer_options": [
      {"value": "adult", "label": "Adult card"},
      {"value": "child", "label": "Child card"}
    ],
    "default": "teen"
  },
  {
    "type": "text_question",
    "key": "reminder_email",
    "label": "Email for due-date reminders",
    "prefill": "patron.email",
    "messages": {"response.not_an_option": "Pick one of the listed branches."}
  },
  {
    "type": "choice_question",
    "key": "pickup_branch",
    "label": "Where will you collect your card?",
    "select": "one",
    "answer_options": [{"value": "riverside", "label": "Riverside"}],
    "answer_options_from": "context.branches"
  }
]
```

`card_type` is `document.invalid_default`, no option carrying `teen`.
`reminder_email` is `document.invalid_context_path` with `field` `"prefill"`,
the path not starting at `context`, and `document.unknown_message_code`, a
text question raising no `response.not_an_option`. `pickup_branch` is
`document.conflicting_options`.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". A `default`, `prefill`, `help`, `messages` or `answer_options_from`
on a question type that does not name it is dropped at admit today, and this
entry reads each; a choice question carrying `answer_options_from` and no
`answer_options` is refused `document.missing_field` today and is admitted
here. It also adds refusals, the other mark the README names as sufficient:
each new code in the table above refuses documents the package as it stands
admits. And it changes what resolution answers: a resolved question node
carries `value` where the root holds a response for it, which it does not
today.

### What is unchanged

A document carrying none of the five fields is admitted and validated exactly
as before, finding for finding, and resolved and presented as before but for
one key: a question node whose response the root holds carries it as `value`.
Every finding keeps its code, its `field`, its `node_key`, its `position` and
its `message`, and gains `author_message`, `nil` wherever no `messages`
sets it. The secret question amendment above stands as written, but for the
two calls it left open and this entry answers - whether the other question
types carry `help`, and what a question node presents of a response the root
holds - and for `messages`, which it now carries. The choice amendment's
checks of authored options stand for every choice question that carries
them. `Riddler.Journey` gains no function and no argument, and
`Riddler.Screens` gains no function. `type` stays an open string in the
schema, and the screen document schema types none of the new fields. The
vocabulary is the record's: `responses`, `context`, `outcome`, `writes`,
`nodes`, and a question owns its `answer_options`.

### What this does not decide

- A locale map for `messages`, which waits for an i18n design.
- Whether a `default` is put to the question's `format`, `pattern` or
  selection bounds at admit.
- A diagnostic for a prefill path the context does not carry, and whether
  an option list at a context path that is only partly malformed keeps its
  well-formed entries rather than resolving to no options.
- A `condition` on an option read from context, and a template in its label.
- How a renderer draws `help` or a `value`, and how a client shows a
  finding's `author_message`.
- A path rooted anywhere but `context`, and a path segment outside the key
  shape.

---

Noted 2026-11-19. The amendments above headed "a `secret_question` node
type, validated on plaintext and sealed by the host before it is stored" and
"a question's `default`, `prefill`, `help`, `messages` and
`answer_options_from`, its presented `value`, and a finding's
`author_message`" move from `proposed` to `accepted`, each Status line flipped
in place and nothing else in them reworded. The flip was decided by the
conductor under a standing consent, 2026-11-19.

Both shipped in riddler 0.5.0, the commit tagged `v0.5.0` (`e315ef2`) and
published on Hex. Both were re-verified at the tag, every cite re-located by
anchor there; `main` is that commit. What was read:

- Each amendment said that nothing it describes "is citable from `lib/` until
  they land". The code half is on `main`: `afe05a8` for the secret question's
  admission, resolution and response validation, `be85db1` for the seal and
  `3e9562b` for its presented form; `78acd87`, `2aaa7ce`, `3ccc5d0` and
  `c631174` for `default` and `prefill` with the presented `value`, for
  `help`, for `messages` with `author_message`, and for
  `answer_options_from`; `5806fcf` for the corpus cases. So their sentences on
  the package as it stood at `5822517` and at `afe05a8` - that a document
  naming `secret_question` answers `document.unknown_type`, that `@types` in
  `lib/riddler/screens/registry.ex` does not name it, and that the seal and
  the presented form are still to land - describe the code before that half.
  `@types` now names `secret_question`, implemented by
  `Riddler.Screens.Type.SecretQuestion`, and the private `node_findings` in
  `lib/riddler/screens/document.ex` now takes the document's secret keys as
  a second argument.
- `SecretQuestion.fields/0` requires `label` and names `required`, `help`,
  `messages`, `default` and `prefill`, the last two only so that its
  `validate/1` refuses them, `document.secret_initial_value`, one finding per
  field with its `field` naming which and its message naming nothing they
  hold; a `placeholder`, `format` or `pattern` is dropped at admit.
  `SecretQuestion.sealed?/1` holds the sealed form to one key, `"sealed"`,
  holding a string. The private `secret_findings/2` in
  `lib/riddler/screens/validation.ex` runs the four checks in the order the
  secret question amendment gives.
- `Riddler.Screens.seal_secrets/4` and its `sealer` type are that
  amendment's typespecs. The internal module `Riddler.Screens.Seal` finds
  `response.invalid_shape` and `response.unsealed_secret` across every secret
  question the document declares, in document order, before the sealer is
  first applied; leaves an absent, blank or sealed response as written;
  applies the sealer once per plaintext, a variant's candidates included and
  no condition read; stops at the first answer that is not `{:ok, string}`
  with `response.seal_failed`; and rescues nothing. A screen key the document
  does not declare answers `{:error, :no_such_screen}`. The corpus holds the
  seal as `screens.seal_secrets` in `corpus/screens/seal_secrets.json`, and
  `priv/schemas/corpus-case.schema.json` states the fixed test sealer.
- The private `secret_reference_findings/3` in
  `lib/riddler/screens/document.ex` raises `document.secret_reference` for a
  condition, every template field, an option label and a `writes` entry that
  names `responses.<key>` or a path under it, a template's paths read
  through the internal `Riddler.Template.paths/1`, so an output, a tag's
  operand and a filter's argument are each caught. The private `reading/2` in
  `lib/riddler/screens.ex` removes every secret question's response from the
  root a condition and a template read, and the private `held/2` sets
  `held` from the root the host passed.
- Nothing under `lib/` names `Logger` or telemetry. `mix.exs` names the
  `:logger` application in `extra_applications`, as it did at `5822517`.
- The internal module `Riddler.Screens.Messages` gives each type exactly the
  codes the question fields amendment's table gives it, and keeps `messages`
  string-keyed; `Riddler.Finding` carries `author_message` as its sixth field,
  `nil` unless a question's `messages` keys the finding's code, and
  `priv/schemas/finding.schema.json` names it. The screen document schema is
  unchanged since `v0.4.0`, so it types none of the new fields and still says
  "schema-valid means admitted". `encode_findings/1` in
  `lib/riddler/corpus.ex` still compares a finding by `"code"`, `"field"` and
  `"node_key"`.
- Every worked example of both amendments was run at `e315ef2` and answers as
  written: the PIN screen validated against each response listed, sealed
  with a sealer that seals and with one answering `{:error, :key_unavailable}`
  (whose finding's message carries neither placeholder), and presented with
  `held` true and false; the three authored nodes and the unvalidated
  resolve; the patron details screen resolved, presented and validated
  against each root given; and the three authored nodes.

Three sentences are read, not changed:

- The secret question amendment's "What is unchanged" says that every
  existing type keeps its fields and that no message changes. The question
  fields amendment above answers that: it gives the other question types
  their fields, every finding `author_message`, and the secret question
  `messages`, and names the two calls the secret question amendment left
  open.
- Both amendments say `Riddler.Journey` "gains no function and no argument".
  That is about each amendment's own work, as ADR-0005's amendment of
  2026-11-18 says under "What is unchanged"; that amendment adds
  `Riddler.Journey.decode_submit/1`.
- The question fields amendment cites ADR-0005's amendment of 2026-11-18 "at
  `proposed`". That amendment moves to accepted in the same request, by the
  note of this date at the foot of ADR-0005.

The notes above that read either amendment stand under the acceptance.

---

Noted 2026-11-19, bead rd-lvoj, four items carried out of the review of the
amendment above headed "a `secret_question` node type, validated on plaintext
and sealed by the host before it is stored". Four notes by addition, each read
against `main` at `10fe9cd`. Nothing above is changed; each paragraph below
says what the text above means now.

**The secret question amendment and ADR-0001's rules on a kind's surface.**
ADR-0001's Decision says that each kind exposes admit, validate and resolve
"as pure functions, plus at most one kind-specific check", that "A kind that
wants a second check is a record", and, of the screens kind's public runtime,
that "Surface beyond those functions is added by a record, not by a commit";
it says a capability name "is part of the contract and changes only by a
record". The amendment above cites none of these sentences, and it is the
record each of them asks for: it adds `Riddler.Screens.seal_secrets/4` and the
corpus capability `screens.seal_secrets`, named `<kind>.<function>` as that
record's capability rule requires. At `10fe9cd` the function is public in
`lib/riddler/screens.ex`, and the capability is in the `capability` enum of
`priv/schemas/corpus-case.schema.json`. ADR-0001's "They are pure: same
inputs, same outputs, no process state, no I/O." is said of the functions its
paragraph names, and `seal_secrets/4` is not among them; the amendment states
the function's own terms, that it "is pure apart from the sealer", and the
function's `@doc` says the same ("This function is pure apart from it").
Whether `seal_secrets/4` is a second kind-specific check, or a step that is
not a check, this note does not decide: on either reading the sentence after
the rule is met, because the surface came by a record. The capabilities
ADR-0001's paragraph headed "A corpus capability is named
`<kind>.<function>`." lists are what that version emitted; at `10fe9cd` the
enum also names `screens.seal_secrets`. That list is ADR-0001's
to restate, as the note above of 2026-09-18 for bead rd-d9n says of a count in
that record ("ADR-0001 is where its own count is stated and where it is
restated"), and nothing is written there.

**The root `held` reads is the root the host passed.** The amendment above
says a presented secret question's `held` is `true` "where the root's response
for the question is the sealed form", and, under the same heading's resolve
rule, that each secret question's response "is removed from that root's
`"responses"`" for the root a condition and a template read. The root `held`
reads is the host's, before that removal: the amendment's own sentence "it is
the root a condition or a template reads that loses it" says which root loses
the response, and the note above of this date says that the private `held/2`
"sets `held` from the root the host passed". At `10fe9cd` both
`Riddler.Screens.resolve/2` and `Riddler.Screens.resolve_screen/3` compute
`held` from the root they are handed, and the root a condition and a template
read by passing that same root to the private `reading/2`; the module's
documentation says `held` "is read before the secret responses are
removed from the root a condition and a template read".
`Riddler.Journey.present/3` presents the screen `resolve_screen/3` answers, so
a presented node carries the same `held`. Read "the root's response" above as
the response in the root the host passed.

**What the reason given for `response.unsealed_secret` covers.** The amendment
above refuses a plaintext or wrong-shaped response to a secret question
another screen declares "because sealing it here would make it held without
the validation of the screen it belongs to, and passing it on would hand the
engine a plaintext". The same call seals every secret question the named
screen declares "whatever its condition", and a question a condition hid is
not checked by `validate_screen/3` or `/4`. So the first half of that reason
holds of a hidden secret question on the named screen as well, and does not
distinguish the two; what the call distinguishes on is declaration, since it
takes no `context` and reads no condition. What a hidden question on the named
screen goes without, read at `10fe9cd`, is nothing the seal does not hold its
response to itself: the private `secret_findings/2` in
`lib/riddler/screens/validation.ex` raises nothing for a string that is not
blank, `response.required` only for nothing answered, and
`response.invalid_shape` for any other shape; the internal
`Riddler.Screens.Seal` refuses that same wrong shape on the named screen's own
secret questions (its private `own_refusal/2`) and leaves nothing answered
unsealed (its private `left_alone?/1`), so a plaintext it seals is one the
validation of a shown question would have passed. The same is true of another
screen's question, so the refusal rests on the reason's second half and on the
call sealing one named screen. This note adds no reason and changes no answer:
the refusal, and the seal of a hidden question on the named screen, stand as
the amendment decides them.

**What a sealed value is, and the typespec beside it.** The amendment above
decides that "The sealed form is exactly `{"sealed": <string>}`", and that an
object carrying any other key, or a `"sealed"` that is not a string, is the
wrong shape. Its Typespecs section writes
`@type sealed :: %{required(String.t()) => String.t()}`, which admits any
string-keyed map of strings, under a comment saying the sealed form "is
exactly %{"sealed" => handle}". Where the two differ the decided text governs
(`docs/adr/README.md`, "Which passage governs"), and this record calls its
typespecs "a contract for the code half rather than a second source of
truth". An Elixir typespec cannot name a string literal as a map key, so the
one-key rule is stated by the decided text and that comment, not by the type:
read the type as narrowed to the one key `"sealed"`. At `10fe9cd` `lib/`
declares no `sealed` type; the form is checked by `SecretQuestion.sealed?/1`,
which answers `true` only for a map whose `"sealed"` is a string and which
holds no other key, and response validation, `held` and the seal each read
it. The tests "held is true exactly where the host's root holds the sealed
form" and "a plaintext and the sealed form pass; anything else is
response.invalid_shape" in `test/riddler/screens/secret_question_test.exs`
each hold an object with a key beside `"sealed"` off the sealed form, as does
the corpus case "A secret question whose response carries a key beside sealed
is not the sealed form and resolves as not held" in
`corpus/screens/resolve.json`. The record and the code agree that a sealed
value is exactly the one-key form.

**Why a note and not an amendment.** The test `docs/adr/README.md` states
under "Note or Amendment" is whether the entry changes an "answer the record
gave". None of the four does. The first places a decided function and
capability beside the rules of ADR-0001 they were added under and leaves open
the one reading it does not need; the second says which root a phrase above
already meant, as the code and the amendment's own sentence have it; the third
says what a reason given above reaches and leaves the refusal and the seal as
decided; the fourth reads a typespec under the decided text that governs it.
No document, response or call is answered differently, and no refusal is
added.

---

Noted 2026-11-19, bead rd-hih6, five items carried out of the reviews of the
amendment above headed "a question's `default`, `prefill`, `help`, `messages`
and `answer_options_from`, its presented `value`, and a finding's
`author_message`" and of the note of this date that flipped it. Each read
against `main` at `2c0e89c`. Nothing above is changed; each paragraph below
says what the text above means now.

**`seal_secrets/4` is the function the amendment named.** The amendment says
"the codes `seal_secrets/4` raises" and "the `seal_secrets/4` refusals" while
the secret question amendment it names was at `proposed` and no file under
`lib/` defined the function. `Riddler.Screens.seal_secrets/4` is public in
`lib/riddler/screens.ex`, shipped in riddler 0.5.0, and both amendments read
`accepted`. The sentence describes a function that now exists.

**What `missing_variables` names for an `answer_options_from` path.** The
documentation of `Riddler.Screens.Resolved` says `missing_variables` names
"each template variable that was absent". The amendment above reports a path
that reaches no list of options there too, under the question's key, its
`variable` the path as written, and the code does: the private `reported/1` in
`lib/riddler/screens/context_options.ex` returns the path, and `resolve/2`
there answers it beside the node. A path is not a template variable, so that
sentence of the moduledoc is the narrower of the two, and the diagnostic is
what the amendment says it is: an entry names a template variable the root did
not carry, or an options path it did not hold a list at. A host reading an
entry reads `variable` as the name the author wrote, in either case. The
moduledoc is not edited by this note; the amendment is the record of the wider
reading, and `lib/` is unchanged.

**Whose the written form of a path is.** The amendment's opening paragraph
gives "that a path is dotted under `context` with key-shaped segments" to the
decision of the conductor under a standing consent, 2026-11-16, and "the
written form of a path" to this entry's own. Both stand and say different
things. The first decided the shape in one clause: dotted, under `context`,
key-shaped segments. The second is the exact spelling the entry then writes
under `prefill`: the first segment `context`, at least one segment more, each
after the first matching `[a-z][a-z0-9_]*`, and the finding
`document.invalid_context_path` with its `field`. That spelling is
`Riddler.Screens.Value.context_path/1`'s, which `prefill` and
`answer_options_from` both read.

**"Presented" and "resolved" are one moment.** The ruling of 2026-11-16 says a
prefill is read when the screen is "presented"; the amendment decides it is
read "when the screen is resolved". `Riddler.Journey.present/3` answers the
screen `Riddler.Screens.resolve_screen/3` answers, in its data form, as the
amendment says under "The presented `value`", so the root is read once, at
resolve, and that read is what a host presents. Read the ruling's "presented"
as that read.

**Two sentences about the other records' own work.** The note of this date
that flipped the amendments says that both amendments' "gains no function and
no argument" on `Riddler.Journey` is about each one's own work, "as ADR-0005's
amendment of 2026-11-18 says under 'What is unchanged'". ADR-0005's amendment
says that only of the secret question amendment of
2026-11-16 ("is about that amendment's own work"); it adds
`Riddler.Journey.decode_submit/1` itself. The question fields amendment's own
"What is unchanged" says `Riddler.Journey` gains no function and no argument,
and `Riddler.Screens` gains no function: each is said of that entry's own
work, as the same sentence on `Riddler.Finding` is, and `seal_secrets/4` is
the secret question amendment's. Read the flip note's attribution as the
sentence of the 2026-11-16 amendment alone, and the two "gains no function"
sentences as each entry's own.

**Why a note and not an amendment.** None of the five changes an answer the
record gave. The first states that a function described ahead of the code now
exists; the second says what a diagnostic holds and leaves the code and the
amendment as they are; the third and fourth say which text above governs which
point and decide nothing new; the fifth narrows the wording of a note under
the record it cites. No document, response or call is answered differently.

---

Noted 2026-11-23, bead rd-muvv. The amendment above headed "a value of the
wrong type in a field the schema types is not a document" lists the codes
`validate/1` raises for a button's wrong-typed fields as
`document.invalid_validates` and `document.invalid_style`. A button's
`outcome` that is there and is not a string, `null` included, is a third:
`document.invalid_outcome`, raised from riddler 0.6.0 and recorded by the
amendment of 2026-11-19 in ADR-0005 headed "the back request, and a button's
outcome is a string". Read that amendment for the finding's `field`, its
`node_key` and its order against `document.duplicate_outcome`. Nothing above
is changed, and this note decides nothing.

---

## Amendment, 2026-11-24: the children of a screen are `elements`, as `schema_version` 2

Status: accepted (2026-11-26, riddler 0.8.0)

Recorded 2026-11-24, bead rd-jezd. That the children of a screen and of a
container are renamed from `nodes` to `elements` as version 2 of the
document, with a version 1 document still admitted, was ruled by the
operator, 2026-11-24; it reverses the earlier decision that named them
`nodes`, and this entry does not argue that decision again. That every
finding names the element it belongs to as `element_key`, to be revisited
only if a second document kind ever exists, was ruled by the operator,
2026-11-24. That version 1 is admitted until the documents of the hosts in
production have been rewritten to version 2 by the upgrade task, and is then
dropped, was ruled by the operator, 2026-11-24. That the other version's
spelling is refused by one finding naming the refused key, that an absent
`schema_version` stays version 1, that the screen document schema stays one
file describing both versions with its child definition named `element`,
how the corpus holds the two versions, that a resolved screen keeps the
`schema_version` its document declared and spells `elements` for either
version, and that the earlier sentences on the word are superseded by a rule
rather than edited were decided by the conductor under a standing consent,
2026-11-24. The rest - the finding's code and fields, what admission reads
under each version, the renamed surface, the schema's shape, and what a host
changes - is this entry's own, written 2026-11-24 at `proposed`.

Every cite below of the package as it stands is read at `59f58db`. The code
half is separate requests; nothing below is citable from `lib/`, `priv/` or
`corpus/` until they land, so what they add is described here, not cited.
ADR-0005 carries the companion amendment of the same date, headed "a
presented screen carries `elements`, and a finding `element_key`", for the
presented answer and a finding's wire form.

### What the record now decides

**A screen's children are its elements.** What this record calls a node - a
child of a screen, and a candidate of a `variant` - is an element from this
entry on. A version 2 document spells the list a screen carries, and the list
a `variant` carries, `elements`; a version 1 document spells both `nodes`, as
every document has until now. An element's `type`, `key` and `condition`, the
fields each type names, and every rule this record and its amendments state
about a node are unchanged and hold of an element: a key in
`[a-z][a-z0-9_]*`, unique across the whole document; a type the registry
knows; a condition over `context.*` and `responses.*`. The kind stays
`screens`, and the body key `screens`, the modules under `Riddler.Screens`
and the corpus capabilities `screens.*` keep their names. The Consequences
paragraph on the first release's `Riddler.Elements` stands: no module and no
capability is named for the element.

**`schema_version` is 1 or 2.** The envelope's `schema_version` is the
integer `1` or the integer `2`. A document that carries no `schema_version`
is version 1, as it is admitted today (the private
`schema_version_findings/1` in `lib/riddler/screens/document.ex` at
`59f58db` raises nothing for an absent version); version 2 is written
explicitly. A number with no fractional part is its integer, so `2.0` is
version 2, as the amendment above of 2026-10-20 reads `1.0`. Any other
integer is refused `document.invalid_schema_version`, as an integer other
than `1` is today (the module attribute `@schema_version` in the same file);
its message names the two versions this package implements.

**Each version has exactly one spelling, and the other is refused by name.**
In a version 1 document a screen and a `variant` carry their children under
`nodes`; in a version 2 document, under `elements`. A screen or a `variant`
that carries the other version's key - `elements` in a version 1 document,
`nodes` in a version 2 one - is refused by `validate/1` with one finding,
whether or not it also carries its own version's key:

| Finding field | Value |
|---|---|
| `code` | `"document.other_version_spelling"`, a new code |
| `field` | the key refused: `"elements"` or `"nodes"` |
| `element_key` | the key of the screen or the `variant` that carries it, by the rule every finding's key follows: `nil` where that key is absent or is not a string |
| `message` | the code half's, in the register of the existing findings, naming the key the document's version spells |

This is the record's rule under "The vocabulary is fixed here for every
document, case and schema downstream", applied to a version: "nothing is
accepted and rewritten, because a document that is accepted under two
spellings will be authored under both". Neither version admits the other's
key as a second spelling of its own, and no call but the upgrade task's
rewrites a document.

What admission reads under each version:

- A screen's or a `variant`'s children are read from its own version's key
  and from no other. A value under the other version's key is held to the
  shape the schema gives it (below), and is then carried nowhere: nothing
  under it is admitted, validated or resolved, and the one finding above is
  all it raises. So a version 2 screen that spells only `nodes` is admitted
  with no elements and that finding; a version 2 `variant` that spells only
  `nodes` raises that finding and no finding about its missing candidates,
  neither `document.missing_field` nor `document.empty_variant`.
- A screen that carries neither key is not a document, as a screen with no
  list of nodes is not one today (the `admit/1` documentation in
  `lib/riddler/screens/document.ex` at `59f58db`, "a screen with no list of
  nodes"). A screen or a `variant` whose own key holds a value that is not a
  list of elements is not a document either, as today.
- On an element whose type reads no children, `nodes` and `elements` are
  fields the type does not name, dropped at admit with no finding, as `nodes`
  is on such a node today (the private `unread_nodes/1` in the same file).
  The refusal is about the key a screen or a container spells its children
  under, and only a screen and a container have children.
- A version 1 document that spells `nodes` wherever it has children, as
  every document admitted today does, is admitted, validated and resolved as
  at `59f58db`, finding for finding, but for the finding field's name below
  and the spelling of what resolution answers.

**What admission builds is the package's reading, under one name.** The
admitted document is `Riddler.Screens.Document`'s struct, and the struct is
not the JSON: a screen in it carries its children as `elements`, and a
`variant` its candidates as `elements`, whichever version the document was
written in. That is the package reading a document under the one spelling its
version has, not accepting a second spelling of it. The struct keeps
`schema_version` as the document declared it, `nil` where it declared none.

**A resolved screen spells `elements`, for a document of either version.**
`Riddler.Screens.resolve/2` and `resolve_screen/3` answer screens whose
children are `elements`, so the Decision's paragraph "A resolved screen is
the same shape as the screen it came from" now reads: same envelope, same
screen `key` and `title`, elements in the same order, with the same four
differences and one addition. A resolved document keeps `schema_version` as
its document declared it (`resolve/2` in `lib/riddler/screens.ex` at
`59f58db` copies `document.schema_version` onto the `Riddler.Screens.Resolved`
it builds), so a resolved version 1 document carries `schema_version` `1`, or
none, and `elements`. What resolution answers is the package's answer and has
one spelling; a document's version says how the document was written, not how
the answer is. ADR-0005's companion amendment decides the same of the
presented answer.

**Every finding names its element as `element_key`.** `Riddler.Finding`'s
field `node_key` is renamed `element_key`: the same value, a string or `nil`,
by the same rule (the `:node_key` bullet of the `Riddler.Finding` moduledoc at
`59f58db`), on every finding this package raises - the `document.*`,
`response.*`, `submit.*` and `template.*` findings and the `seal_secrets/4`
refusals - whatever version the document is. The struct carries no `node_key`
beside it. In a finding's data form the key is `"element_key"`, and the corpus
compares a finding by `"code"`, `"field"` and `"element_key"` where it
compares by `"node_key"` today (`encode_findings/1` in `lib/riddler/corpus.ex`
at `59f58db`). The diagnostics are unchanged: an entry in
`missing_variables` or `undecidable_conditions` names its element by `key`, as
it names a node today.

**The public surface named for a node is renamed for the element.** At
`59f58db` that surface is the `:node_key` field of `Riddler.Finding`, the type
`Riddler.Screens.Type.node_t/0`, and the `nodes` field of the `screen` types
of `Riddler.Screens.Document` and `Riddler.Screens.Resolved`. Each says
element in its place: the field `:element_key`, the type
`Riddler.Screens.Type.element/0`, and the field `elements`. The documentation
of every module that says node for a screen's child says element. No function
is added or removed by the rename, and no function's arguments change.

**One screen document schema describes both versions.**
`priv/schemas/screen-document.schema.json` stays the one document schema
(`test/packaging_test.exs` at `59f58db` holds the package to exactly one). Its
definition `node` is named `element`. A screen and an element each type
`elements` and `nodes` as a list of elements, and a screen requires one of the
two; `schema_version` stays typed an integer, and the schema's description of
it names the two versions and the key each spells. The schema makes neither
key required nor forbidden by the value of `schema_version`: a document whose
screen or container carries the other version's key is a document, refused by
the finding above, and a `schema_version` other than 1 and 2 is a finding too,
so both stay findings against an admitted document and the schema's own
sentence "schema-valid means admitted" stays true. `finding.schema.json` names
and requires `element_key` in place of `node_key`, and the corpus case schema's
description of a finding in an expected answer names `code`, `field` and
`element_key`.

**The corpus holds both versions.** The version 1 cases stay in their
capability files with their inputs as written; version 2 cases sit beside
them in the same files, under the same capabilities. No capability is added
for a version and no case carries a version of its own: a case's document
says its version in its envelope. The expected side of every case, of either
version, is the package's answer, so a resolved or presented screen in it
spells `elements` and a finding in it carries `element_key`. Among the version
2 cases are the refusal above in both directions.

**The upgrade task, and the end of version 1.** A host rewrites a version 1
document as version 2 with `mix riddler.upgrade`, which takes the path of a
document, or with a pure function the package exposes that takes a decoded
document, for a host to call from its own migration. Each makes exactly two
changes: `schema_version` becomes `2`, and the `nodes` of every screen and
every `variant` becomes `elements`, its list as written. Nothing else in the
document is read or changed, so a document that is wrong stays wrong in the
same way and is refused by the same findings. Version 1 admission ends once
the documents of the hosts in production have been rewritten by the upgrade
task, and that retirement is its own later change: this entry gives it no
date and no release, and until it lands a version 1 document is admitted as
above.

### What a host on riddler 0.7.0 changes

- **Its documents: nothing, to keep them admitted.** This is about the JSON a
  host writes, not about what admission builds from it (the next bullet). A
  version 1 document, with or without `schema_version`, is admitted, validated
  and resolved as before. A host writing a new document may write it at version 2; one rewriting its
  existing documents runs the upgrade task. One case is refused that 0.7.0
  admitted: a version 1 document whose screen or `variant` carries an
  `elements` key, which 0.7.0 dropped as a field it does not know, now raises
  `document.other_version_spelling`.
- **What admission builds.** A screen of the admitted `Riddler.Screens.Document`
  carries its children as `elements`, and a `variant` its candidates as
  `elements`, where they were `nodes` (the `screen` type of
  `Riddler.Screens.Document` at `59f58db` names `nodes:`). This holds for a
  version 1 document too. A host that reads or matches `nodes` on an admitted
  document changes to `elements`.
- **What resolution answers.** A resolved screen's children are `elements`,
  the struct field and the data form's key alike, where they were `nodes`.
- **The exported schemas.** In the screen document schema the definition
  `node` is named `element`, so a host that references
  `#/definitions/node` references `#/definitions/element`. The finding
  schema names and requires `element_key` where it names and requires
  `node_key`, so a host that validates a finding against it reads that key.
- **A finding.** `finding.node_key` is `finding.element_key`, and a finding's
  `"node_key"` in its data form is `"element_key"`.
- **Code naming the types.** `Riddler.Screens.Type.node_t/0` is
  `Riddler.Screens.Type.element/0`.
- **A runtime in another language.** It re-vendors the corpus from the tag of
  the release that makes the change; the expected answers of its version 1
  cases spell `elements` and `element_key` there, and version 2 cases are
  beside them.
- **A presented answer.** ADR-0005's companion amendment says what a client
  of `Riddler.Journey.present/3` reads.

### Typespecs

A contract for the code half, as the record's own typespecs are. Each
replaces the type of the same role in the Typespecs section above; nothing
else there changes.

```elixir
# A screen, in Riddler.Screens.Document and Riddler.Screens.Resolved.
@type screen :: %{key: String.t(), title: String.t(), elements: [element()]}

# Riddler.Screens.Type, in place of node_t/0. A variant carries its
# candidates as :elements.
@type element :: %{
        :type => String.t(),
        :key => String.t(),
        optional(:condition) => String.t(),
        optional(atom()) => term()
      }

# Riddler.Finding: node_key renamed element_key, nothing else changed.
@type t :: %Riddler.Finding{
        code: String.t(),
        message: String.t(),
        field: String.t() | nil,
        element_key: String.t() | nil,
        position: position() | nil,
        author_message: String.t() | nil
      }
```

### Worked examples

These are from patron registration, a visitor becoming a library patron, the
example world the repository names for new teaching text.

A version 2 document:

```json
{
  "schema_version": 2,
  "id": "patron_registration",
  "screens": [
    {
      "key": "patron_details",
      "title": "Get your library card",
      "elements": [
        {
          "type": "text",
          "key": "welcome_back",
          "condition": "context.returning == 'yes'",
          "text": "Welcome back, {{ context.first_name }}."
        },
        {
          "type": "text_question",
          "key": "reminder_email",
          "label": "Email for due-date reminders",
          "required": true,
          "format": "email"
        },
        {
          "type": "variant",
          "key": "card_notice",
          "elements": [
            {
              "type": "text",
              "key": "card_notice_child",
              "condition": "context.age < 13",
              "text": "A parent or guardian signs for a child card."
            },
            {
              "type": "text",
              "key": "card_notice_adult",
              "text": "Your card is ready the same day."
            }
          ]
        },
        {
          "type": "button",
          "key": "details_next",
          "label": "Continue",
          "outcome": "details_submitted"
        }
      ]
    }
  ]
}
```

Its version 1 form is the same document with `"schema_version": 1`, or no
`schema_version`, and both `"elements"` keys spelled `"nodes"`. That version 1
form is what the upgrade task takes, and the document above is what it
writes.

Resolved with `resolve_screen(document, "patron_details", root)`, where the
root's `"context"` is `{"returning": "yes", "first_name": "Ada", "age": 34}`,
either form answers this screen, in its data form:

```json
{
  "key": "patron_details",
  "title": "Get your library card",
  "elements": [
    {"type": "text", "key": "welcome_back", "text": "Welcome back, Ada."},
    {
      "type": "text_question",
      "key": "reminder_email",
      "label": "Email for due-date reminders",
      "required": true,
      "format": "email"
    },
    {"type": "text", "key": "card_notice_adult", "text": "Your card is ready the same day."},
    {"type": "button", "key": "details_next", "label": "Continue", "outcome": "details_submitted"}
  ]
}
```

The variant is replaced by its winner, the child-card notice's condition
being false, and the version the document was written in changes nothing in
the screen. `resolve/2` over the version 1 form answers a resolved document
whose `schema_version` is `1`, or absent, and whose screens spell `elements`.

Things an author might write, and what `validate/1` says of each:

- The version 2 document above with its screen's `"elements"` spelled
  `"nodes"`: one finding, `document.other_version_spelling`, its `field`
  `"nodes"` and its `element_key` `"patron_details"`. The screen is admitted
  with no elements, so nothing under `"nodes"` is checked.
- The version 2 document above with only the `card_notice` variant's
  `"elements"` spelled `"nodes"`: one finding, `document.other_version_spelling`,
  its `field` `"nodes"` and its `element_key` `"card_notice"`, and no
  `document.missing_field` or `document.empty_variant` for the variant.
- The version 1 form with its screen's `"nodes"` spelled `"elements"`: one
  finding, `document.other_version_spelling`, its `field` `"elements"` and its
  `element_key` `"patron_details"`.
- Either form with `"schema_version": 3`: `document.invalid_schema_version`,
  its `field` `"schema_version"` and its `element_key` `nil`.

Validated with `validate_screen(document, "patron_details", root)`, where the
root's `"responses"` holds `"reminder_email": "ada-at-example"`, either form
answers one finding, `response.format`, its `field` `"format"` and its
`element_key` `"reminder_email"`, where riddler 0.7.0 answers the same finding
with `node_key` `"reminder_email"`.

### Which sentences this supersedes

By rule, not one by one. From this entry on, wherever this record, its
amendments and its notes say node, nodes or `node_key` of a child of a screen
or of a container, read element, `elements` and `element_key`; `nodes` stays
the key a version 1 document spells, and only there. Nothing above is edited:
the dated amendments and notes stay as written, and each reads under this
rule, and the rule governs, not a list. Among the sentences of the Decision
that it reaches are these, by their lead sentences:

- "A document is a JSON object with an envelope and screens." - its
  "`schema_version`, an integer, `1` in this version" reads `1` or `2`, as
  above.
- "A screen is `key`, `title` and `nodes`." - a screen is `key`, `title` and
  `elements` at version 2, and `nodes` at version 1.
- "Every node has a `type`, ...", "Every node has a `key`." and "A node may
  carry a `condition`, ..." - each is said of an element.
- "The node vocabulary, `responses`, buttons, `outcome` and `writes` are the
  screens kind's and no other's." - the element vocabulary.
- "The v1 types are `heading`, `text`, `text_question`, `button` and
  `variant`." - its "`variant` carries `nodes`, a list of candidate nodes"
  reads `elements` at version 2.
- "A resolved screen is the same shape as the screen it came from." and "A
  resolved document carries `diagnostics`." - as above.

The rule reaches every other sentence of the Decision that says node for a
screen's child as well. Beside the Decision, among the passages it reaches
are the Context's "what a node is" and the fixture's "eighteen nodes", the
Consequences paragraph on the JSON Schema ("the screen and the common node
fields"), the Typespecs' `screen` and `node_t`, and the worked examples'
resolved screen, which spells `nodes` and now spells `elements`. The worked examples' `variant` is a
version 1 document's and stays one.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". The Decision answers a `schema_version` of `2` with
`document.invalid_schema_version`, and this entry admits it. A resolved screen
answers its children as `nodes` and a finding carries `node_key`, and this
entry answers `elements` and `element_key`. It also adds a refusal, the other
mark the README names as sufficient: a version 1 screen or `variant` carrying
an `elements` key is admitted at `59f58db`, the key dropped, and this entry
refuses it.

### What is unchanged

A version 1 document that spells `nodes` is admitted, validated and resolved
as before, finding for finding: every finding keeps its code, its `field`, its
`position`, its `message` and its `author_message`, and the key it carried as
`node_key` it carries as `element_key`. Every element type, every field, every
finding code but the one this entry adds, every refusal and every resolution
rule stands. `responses.<key>` still addresses a question's response by the
question's key. The rename adds no function and no argument; the upgrade task
and the pure function beside it, named above, are the one addition. The
runtime dependencies stay `predicator` and `solid`. The vocabulary is the
record's: `responses`, `context`, `outcome`, `writes`, `elements` (and `nodes`
in a version 1 document), `element_key`, and a question owns its
`answer_options`.

### What this does not decide

- When version 1 admission ends, beyond the ruling that it ends once the
  documents of the hosts in production are rewritten, and what that later
  change refuses.
- What the upgrade task does with a document that is not version 1 - one
  already at version 2, one of another version, or a version 1 document that
  already carries an `elements` key - beyond the rule that it reads and changes
  nothing but the version and the key.
- Which key a document of a version other than 1 and 2 is read under, beyond
  its `document.invalid_schema_version`.
- ADR-0001's sentences that compare a corpus finding by `code`, `field` and
  `node_key`: from the release that renames the field they describe the
  comparison by `element_key`, and that record is not amended here.
- How a renderer draws an element.

---

## Amendment, 2026-11-24: `image`, `divider` and `link`, the URL rule, the date and time formats, the hints and an accessible label

Status: accepted (2026-11-26, riddler 0.9.0)

Recorded 2026-11-24, bead rd-6sdv. Eight additions to the vocabulary were
ruled by the operator, 2026-11-24, with the dates as `text_question`
formats and the slider as a hint rather than new types: `image`, `divider`,
the `date`, `time` and `datetime` formats, `style` and `step` on
`text_question`, the `chips` and `searchable` hints on `choice_question`, an
option `description`, `link`, and `style` on `text`. That an image's `src`
and a link's `href` take `https:` and host-relative URLs, and that an image's
`src` also takes a `data:` URL, was ruled by the operator, 2026-11-24; which
`data:` URLs - `data:image/png`, `image/jpeg`, `image/gif` and `image/webp`,
base64 only, in a literal `src` only, at most 64 KiB of encoded text, with
`image/svg+xml` refused - was ruled by the operator, 2026-11-24. An optional
accessible label and description on every element is in the scope of the
bead this entry is recorded for. The rest - every field name, hint name,
finding code and check below, the `datetime` shape, what resolution answers,
how a refused URL is reported, and the schema step - is this entry's own,
written 2026-11-24 at `proposed`.

Every cite below of the package as it stands is read at `d2e2d94`. The code
half is separate requests; nothing below is citable from `lib/`, `priv/` or
`corpus/` until they land, so what they add is described here, not cited.
ADR-0005 carries the companion amendment of the same date, headed "a
presented screen carries `image`, `divider` and `link`, the new formats and
hints, and an accessible label", for what of this crosses the wire.

Everything this entry adds is added: a document that uses none of it is
admitted, validated and resolved as at `d2e2d94`, finding for finding, with
the two exceptions this entry names under "A bound is in its format's
shape" and "What is unchanged".

### What the record now decides

**The element types are `heading`, `text`, `image`, `divider`, `link`,
`text_question`, `choice_question`, `boolean_question`, `secret_question`,
`button` and `variant`.** Three display types join the eight the registry
names (the module attribute `@types` in `lib/riddler/screens/registry.ex` at
`d2e2d94`), and each is a type in a document of either `schema_version`: the
version says how a screen spells its children, as the amendment above of
this date decides, and not which types it may hold. None of the three is a
question: none is answered, none is addressed by `responses.<key>`, and none
is checked by response validation. Every rule this record states about an
element holds of them - a `key` in `[a-z][a-z0-9_]*`, unique across the
document, and an optional `condition`.

**An `image` carries `src` and `alt`, and optionally `size` and `fit`.**

- `src` is required. It is a literal URL or a path under `context`, and never
  a template: it is not compiled, and a `{{` or a `{%` in it is refused (the
  URL rule below). Which of the two it is, is read from its text: a string
  that begins `context.` is a path, written as a `prefill` is and held to
  the same rule (`Riddler.Screens.Value`'s `context_path/1` at `d2e2d94`);
  every other string is a literal URL. The
  two cannot be mistaken for each other, because no URL the rule admits
  begins with `context.`, and no path begins with `https:`, `data:` or `/`.
- `alt` is required and is a template in the ADR-0003 subset. It is what a
  visitor who cannot see the image is told. The empty string is admitted and
  marks the image as decorative: a renderer tells such a visitor nothing.
- `size` and `fit` are hints a renderer reads, each a string from an open set
  the renderer owns (the hints table below).

**A `divider` carries no field of its own.** It is a rule between the
elements before and after it. It carries `type`, `key`, an optional
`condition` and the accessible fields every element may carry, and a field it
does not name is dropped at admit with no finding, as on every type.

**A `link` carries `label` and `href`, and optionally `style`.** `label` is a
template in the subset, the text a visitor reads. `href` is a literal URL or
a path under `context`, told apart as an image's `src` is, never a template,
and held to the URL rule below. `style` is a hint (the hints table). A link
raises no outcome: it carries no `outcome`, no `writes` and no `validates`,
and each is a field it does not name, dropped at admit with no finding. A
link does not submit the screen, is never among the outcomes a presented
screen lists, and following one is the client's navigation, of which this
package hears nothing.

**`style` on a `text`.** A `text` may carry `style`, a hint: `body` and
`caption` are the names offered, and a `text` with no `style` is `body`.

**The URL rule.** A literal URL is checked at admit, by `validate/1`; a path
is checked for its shape at admit and its value is checked at resolve. What
each field admits:

| Field | `https:` | host-relative | `data:` image |
|---|---|---|---|
| an image's `src`, a literal | admitted | admitted | admitted, as bounded below |
| an image's `src`, a path's value at resolve | admitted | admitted | refused |
| a link's `href`, a literal | admitted | admitted | refused |
| a link's `href`, a path's value at resolve | admitted | admitted | refused |

Any other scheme - `http:`, `javascript:`, `mailto:`, `file:` and every
scheme this table does not name - is refused wherever it is written. The
three forms are exact:

- **An `https:` URL** is a string that begins `https://`, as written in lower
  case, whose host, as the standard library's `URI.parse/1` reads it, is a
  non-empty string.
- **A host-relative URL** is a string that begins with `/` whose second
  character, where it has one, is neither `/` nor `\`. A string that begins
  `//` or `/\` names another host to a browser, and is refused.
- **A `data:` image** is a string that begins with exactly one of
  `data:image/png;base64,`, `data:image/jpeg;base64,`,
  `data:image/gif;base64,` and `data:image/webp;base64,`, as written in lower
  case and with no other parameter, followed by a non-empty payload that the
  standard library's `Base.decode64/1` decodes: the base64 alphabet, padded,
  its length a multiple of four. The whole `src` string, its prefix
  included, is at most 65,536 bytes. `data:image/svg+xml` is refused
  whatever its encoding, because an SVG image can carry script; so is every
  other media type, a `data:` URL that is not base64, and one over the bound.

And of every form: no space, no other whitespace and no ASCII control
character (U+0000 to U+001F, and U+007F) anywhere in it, and no `{{` and no
`{%`, which mark a template where none is read. Nothing is trimmed, folded or
rewritten: a URL is admitted as written or refused, and a resolved one is
what the document or the context wrote.

At admit, a literal the rule refuses is `document.invalid_url`, its `field`
`src` or `href` and its `element_key` the element's. Its message says which
part of the rule the value fails and names the field, and never quotes a
`data:` URL's payload. A path that is not a path under `context` is not a
URL either: a string that begins `context.` and does not pass
`context_path/1` is `document.invalid_context_path`, its
`field` `src` or `href`, as a `prefill` is.

At resolve, a path's value is read from the root's `context` when the
element is shown. Where the path reaches a string the table admits for that
field, the resolved element carries that string as its `src` or `href`.
Where it reaches nothing, a value that is not a string, or a string the rule
refuses - a `data:` URL included - the element is dropped from the resolved
screen, as a hidden element is absent, and reported in `missing_variables`,
its `key` the element's and its `variable` the path as written. That is the
report a choice question's `answer_options_from` gives for a path holding no
list of options (the `Riddler.Screens.Resolved` moduledoc, "The
diagnostics", at `d2e2d94`), and the diagnostics keep the shape they have.
The refused value is not written into the diagnostics, into a finding or
anywhere else. A dropped element is reported once, by its path, and its
templates are not rendered, so it contributes no other missing variable. A
hidden element's path is never read and is not reported. The drop comes
after a `variant`'s winner is chosen: a winner that is dropped leaves its
`variant` resolving to nothing, and the next candidate is not considered.

**The date and time formats.** A `text_question`'s `format` may name `date`,
`time` or `datetime`, beside the five the package knows (the module attribute
`@formats` in `lib/riddler/screens/document.ex` at `d2e2d94`). The response is
a string in every case, as an `integer` or a `number` response may be:

| Format | The shape | Example |
|---|---|---|
| `date` | `YYYY-MM-DD`, a calendar date that exists | `2026-11-24` |
| `time` | `HH:MM` or `HH:MM:SS`, 24-hour, hours `00` to `23`, minutes and seconds `00` to `59` | `09:30` |
| `datetime` | a `date` and a `time` joined by `T`, then `Z` or an offset `+HH:MM` or `-HH:MM` | `2026-11-24T09:30:00-07:00` |

No fraction of a second, no lower-case `t` or `z`, no week or ordinal date,
and no other ISO 8601 form is admitted. A `time` written `HH:MM` is the same
time as `HH:MM:00`, and two `datetime` values are compared as the instants
they name, so `2026-11-24T16:30:00Z` and `2026-11-24T09:30:00-07:00` are equal.

Response validation applies them as it applies the existing formats (the
private `checks/2` in `lib/riddler/screens/validation.ex` at `d2e2d94`): a
blank response is the business of `required` alone; the response is read with
the whitespace around it set aside, as the `email` and numeric checks read
it; a response that is not a string, or not in the format's shape, is
`response.format`, field `format`; and one before `min` or after `max` is
`response.out_of_range`, its `field` naming the bound, both bounds inclusive.
A question's `messages` keys the same three codes it keys today (the module
attribute `@codes` in `lib/riddler/screens/messages.ex` at `d2e2d94`), and a
`default` on such a question is held to being a string, as on any text
question.

**A bound is in its format's shape.** `min` and `max` on a `text_question`
are read only by a format that reads them, and a bound that is there is now
held to that format's shape at admit:

| `format` | A `min` or a `max` that is there must be | `min` after `max` |
|---|---|---|
| `date`, `time`, `datetime` | a string in the format's shape | refused |
| `integer`, `number` | a number | admitted, as at `d2e2d94` |
| any other, or none | anything: nothing consults it, and no finding | - |

Either failure is `document.invalid_bound`, its `field` the bound: `min` or
`max` for a bound not in the shape, and `max` for a `min` after it. For the
numeric formats this is a new refusal of a document `d2e2d94` admits: there a
bound that is not a number is never consulted, so a question bounded by one
bounds nothing (the private `range_findings/2`, `under?/2` and `over?/2` in
`lib/riddler/screens/validation.ex` at `d2e2d94`). An author who writes
`"min": "18"` meant a bound, and is now told. A numeric `min` above its `max`
is left as it is: this entry decides nothing new of it.

**`style` and `step` on a `text_question`.** `style` is a hint: `multiline`,
a field for more than one line of text, and `slider` and `stepper`, read with
the `integer` and `number` formats, are the names offered. `step` is the
increment a `slider` or a `stepper` moves by, and is a hint too. It is read
only with the numeric formats: with `integer` it is an integer above zero, a
number with no fractional part counting as one; with `number`, a number above
zero. A `step` that is there and is not so with a numeric format is
`document.invalid_step`, its `field` `step`; with any other format, or none,
it is a field nothing consults, as a `pattern` is without its format, and
raises nothing. Response validation does not read `step`: a response between
the bounds is admitted whatever the step. A renderer that draws no slider or
stepper draws the field it would draw with no `style`, and loses nothing.

**`chips`, `searchable` and an option's `description` on a
`choice_question`.**

- `chips` joins the names offered for a choice question's `style`, for
  either `select`.
- `searchable` is a boolean hint, default false: true asks a renderer to let
  the visitor filter the options. It changes nothing a response is checked
  against. One that is there and is not a boolean is `document.invalid_hint`,
  its `field` `searchable`.
- An authored option may carry `description`, beside `value` and `label`: a
  line a renderer shows under the option's label, a template in the subset.
  An option read from `context` by `answer_options_from` carries its `value`
  and its `label` and nothing else, as at `d2e2d94`: a `"description"` the
  host's list carries is not read.

**An accessible label and description on every element.** Every element, of
every type, may carry `accessible_label` and `accessible_description`, each
optional and each a template in the subset. `accessible_label` is the name an
assistive technology gives the element where the visible text is not enough;
`accessible_description` is a longer account it may read after the name. A
renderer reads them; this package checks them only as templates. They join
the fields every element carries whatever its type (the module attribute
`@common_fields` in `lib/riddler/screens/document.ex` at `d2e2d94`), so they
are not in any type's `fields/0`. A `variant`'s own pair is carried nowhere,
because a `variant` is replaced by its winner, which carries its own.

**The hints.** Each is presentation, which is not this package's to
enumerate. A name a hint does not offer, or one offered for another case, is
passed through, as a button's `style` is (the private `style_findings/1` in
`lib/riddler/screens/type/button.ex` at `d2e2d94`):

| Type | Field | Names offered | A value admission refuses | With none |
|---|---|---|---|---|
| `text` | `style` | `body`, `caption` | not a string: `document.invalid_style` | `body` |
| `image` | `size` | `icon`, `avatar`, `small`, `medium`, `large`, `banner` | not a string: `document.invalid_hint` | the renderer's |
| `image` | `fit` | `contain`, `cover` | not a string: `document.invalid_hint` | the renderer's |
| `link` | `style` | `inline`, `button` | not a string: `document.invalid_style` | the renderer's |
| `text_question` | `style` | `multiline`, `slider`, `stepper` | not a string: `document.invalid_style` | a field for one line |
| `text_question` | `step` | a number, as above | as above: `document.invalid_step` | none |
| `choice_question` | `style` | `radio`, `dropdown`, `chips` for one; `checkboxes`, `list`, `chips` for many | not a string: `document.invalid_style`, unchanged | the renderer's, by the number of options |
| `choice_question` | `searchable` | `true`, `false` | not a boolean: `document.invalid_hint` | `false` |

**The template fields.** The fields a document writes as templates were
`text`, `label`, `placeholder` and `help` (the module attribute
`@template_fields` in `lib/riddler/screens/document.ex` at `d2e2d94`), with an
option's `label` beside them. They are now those, `alt`, `accessible_label`
and `accessible_description`, with an option's `label` and `description`
beside them. Each is compiled at admit by the code an editor calls, and one
holding a construct outside the subset, or a value that is not a string, is
`document.invalid_template` (the private `refusals/4` in the same file at
`d2e2d94`). Each is rendered at resolve, a variable the root does not carry
rendering as the empty string and reported in `missing_variables` under the
element's key, an option's under its question's. A template that names a
secret question's response is refused as every template field's is.
`src`, `href`, `size`, `fit`, `style`, `step` and `searchable` are literal.

**What resolution answers.** A resolved element is the element with no
`condition` and its templates rendered, as before, and each type here is
carried with its fields in this form:

| Type | The resolved element carries |
|---|---|
| `image` | `src` (the literal, or the path's value), `alt` rendered, and `size` and `fit` where the document wrote them |
| `divider` | nothing beyond `type` and `key` |
| `link` | `label` rendered, `href` (the literal, or the path's value), and `style` where written |
| `text` | `text` rendered, and `style` where written |
| `text_question` | as before, with `style` and `step` where written; `min`, `max` and `format` as before |
| `choice_question` | as before, with `searchable` where written and each authored option's `description` rendered where written |
| every type | `accessible_label` and `accessible_description` rendered, where written |

No resolved element carries a path: an image or a link whose `src` or `href`
was a path carries the value it reached, or is absent. A hint the document did
not write is not added: a `text` with no `style` resolves with none, and is
`body`.

**The finding codes.** Every finding below carries the element's key as its
`element_key` and a `field` naming what it is about. The messages are the
code half's, in the register of the existing findings, and the enumeration
stays the code half's tests' as the Decision delegates it; this table names
the codes.

| Code | Raised for | Reused or new |
|---|---|---|
| `document.missing_field` | an image without `src` or `alt`; a link without `label` or `href` | reused, its meaning unchanged |
| `document.invalid_url` | a literal `src` or `href` the URL rule refuses | new |
| `document.invalid_context_path` | a `src` or `href` read as a path that is not a path under `context` | reused: a `prefill` or `answer_options_from` that is not one |
| `document.invalid_template` | an `alt`, an `accessible_label`, an `accessible_description` or an option's `description` that is not a string or holds a construct outside the subset | reused: a template field, which each now is |
| `document.invalid_style` | a `style` on a `text`, a `link` or a `text_question` that is there and is not a string | reused: it reads for any element whose type names `style` |
| `document.invalid_hint` | a `size` or `fit` that is not a string; a `searchable` that is not a boolean | new |
| `document.invalid_step` | a `step` with a numeric format that is not a number above zero, or with `integer` not an integer | new |
| `document.invalid_bound` | a `min` or `max` not in its format's shape; with a date or time format, a `min` after its `max` | new |
| `document.unknown_format` | a `format` naming no format the package knows | reused; `date`, `time` and `datetime` are formats it knows |
| `response.format` | a date or time response that is not a string in its format's shape | reused |
| `response.out_of_range` | a date or time response before `min` or after `max`, its `field` the bound | reused |

A refused URL at resolve raises no finding: resolution reports, it does not
refuse, as the Decision says, and its report is the `missing_variables` entry
above.

**The schema step: `priv/schemas/screen-document.schema.json` names the two
accessible fields and types nothing new.** Its `element` definition describes
the fields every element shares, and it gains `accessible_label` and
`accessible_description` there, each with a description and no `type`, so
that a value of the wrong type is the finding `document.invalid_template`
against an admitted document rather than a reason it is not a document, as
an element's `label` is. Every other field this entry adds is a field a type
names, carried through untouched and typed nowhere in the schema, as the
schema's own description of an element says of such fields. `type` stays an
open string. Nothing else in the schema moves.

### Typespecs

A contract for the code half, as the record's own typespecs are. An admitted
element is atom-keyed, and a resolved one has the same shape with no
`:condition` and its templates rendered.

```elixir
# On every element, beside :type, :key and :condition.
@type accessible :: %{
        optional(:accessible_label) => String.t(),
        optional(:accessible_description) => String.t()
      }

# :type is "image". :src is a URL, or a path under context before resolve.
@type image :: %{
        :type => String.t(),
        :key => String.t(),
        optional(:condition) => String.t(),
        :src => String.t(),
        :alt => String.t(),
        optional(:size) => String.t(),
        optional(:fit) => String.t()
      }

# :type is "divider".
@type divider :: %{
        :type => String.t(),
        :key => String.t(),
        optional(:condition) => String.t()
      }

# :type is "link". :href is a URL, or a path under context before resolve.
@type link :: %{
        :type => String.t(),
        :key => String.t(),
        optional(:condition) => String.t(),
        :label => String.t(),
        :href => String.t(),
        optional(:style) => String.t()
      }

# Added to a text: optional(:style) => String.t()
# Added to a text_question: optional(:style) => String.t(),
#   optional(:step) => number()
# Added to a choice_question: optional(:searchable) => boolean()
@type answer_option :: %{
        :value => String.t(),
        :label => String.t(),
        optional(:description) => String.t()
      }
```

### Worked examples

These are from patron registration, a visitor becoming a library patron, the
example world the repository names for new teaching text.

A version 2 screen using each addition:

```json
{
  "key": "patron_details",
  "title": "Get your library card",
  "elements": [
    {
      "type": "image",
      "key": "library_logo",
      "src": "/images/riverside-library.png",
      "alt": "",
      "size": "banner",
      "fit": "contain"
    },
    {
      "type": "image",
      "key": "branch_photo",
      "src": "context.branch.photo_url",
      "alt": "The front of the {{ context.branch.name }} branch",
      "size": "medium"
    },
    {
      "type": "text",
      "key": "card_intro",
      "text": "A library card is free for everyone who lives in the county."
    },
    {
      "type": "text",
      "key": "card_note",
      "style": "caption",
      "text": "Bring a proof of address when you collect it."
    },
    {"type": "divider", "key": "details_rule"},
    {
      "type": "text_question",
      "key": "birth_date",
      "label": "Date of birth",
      "format": "date",
      "min": "1900-01-01",
      "max": "2026-11-24",
      "required": true,
      "accessible_description": "Written as year, month and day, for example 1990-04-17."
    },
    {
      "type": "text_question",
      "key": "books_per_month",
      "label": "About how many books do you read a month?",
      "format": "integer",
      "min": 0,
      "max": 20,
      "step": 1,
      "style": "slider"
    },
    {
      "type": "choice_question",
      "key": "card_type",
      "label": "Which library card would you like?",
      "select": "one",
      "style": "chips",
      "searchable": false,
      "answer_options": [
        {"value": "adult", "label": "Adult card", "description": "Up to 30 items at a time."},
        {"value": "child", "label": "Child card", "description": "Under 13; a parent or guardian signs."}
      ]
    },
    {
      "type": "link",
      "key": "borrowing_rules",
      "label": "Read the borrowing rules",
      "href": "https://library.example/borrowing-rules",
      "style": "inline",
      "accessible_label": "Read the borrowing rules of {{ context.branch.name }}"
    },
    {
      "type": "button",
      "key": "details_next",
      "label": "Continue",
      "outcome": "details_submitted"
    }
  ]
}
```

Resolved with `resolve_screen(document, "patron_details", root)`, where the
root's `"context"` is
`{"branch": {"name": "Riverside", "photo_url": "https://library.example/riverside.jpg"}}`,
the branch photo carries `"src": "https://library.example/riverside.jpg"` and
`"alt": "The front of the Riverside branch"`, the link carries
`"accessible_label": "Read the borrowing rules of Riverside"`, and every other
element is as written less its template source. The diagnostics are empty.

Resolved where the branch's `"photo_url"` is
`"http://library.example/riverside.jpg"`, an `http:` URL, or is absent, or is
a `data:` URL: the screen has no `branch_photo`, and `missing_variables`
holds `{"key": "branch_photo", "variable": "context.branch.photo_url"}`. The
value is not written into it.

Validated with `validate_screen(document, "patron_details", root)`:

- `"birth_date": "1990-04-17"` is `:ok`; `"1990-02-30"` and `"17/04/1990"` are
  each `response.format`, its `field` `"format"`; `"1890-01-01"` is
  `response.out_of_range`, its `field` `"min"`; and no response at all is
  `response.required`.
- `"books_per_month": "7"` is `:ok`, whatever the `step`; `"25"` is
  `response.out_of_range`, its `field` `"max"`.
- Nothing is checked of the image, the divider, the texts or the link.

Things an author might write, and what `validate/1` says of each:

- The logo's `src` as `"data:image/svg+xml;base64,PHN2Zz48L3N2Zz4="`:
  `document.invalid_url`, its `field` `"src"` and its `element_key`
  `"library_logo"`. As `"data:image/png;base64,iVBORw0KGgo="` it is admitted.
- The logo's `src` as `"//cdn.example/riverside-library.png"`:
  `document.invalid_url`, because it names another host.
- The link's `href` as `"data:image/png;base64,iVBORw0KGgo="`:
  `document.invalid_url`, its `field` `"href"`; a link never takes a `data:`
  URL. As `"https://library.example/rules?branch={{ context.branch.name }}"`:
  `document.invalid_url`, a `href` is never a template.
- The branch photo's `src` as `"context.Branch.photo"`:
  `document.invalid_context_path`, its `field` `"src"`.
- The birth date's `max` as `"24/11/2026"`, or as `20261124`:
  `document.invalid_bound`, its `field` `"max"`. With `"min": "2026-12-01"`
  beside its `max` of `"2026-11-24"`: `document.invalid_bound`, its `field`
  `"max"`.
- The books question's `min` as `"0"`: `document.invalid_bound`, its `field`
  `"min"`. riddler 0.8.0 admits it and bounds nothing by it. Its `step` as
  `0.5`: `document.invalid_step`.
- The card question's `searchable` as `"yes"`: `document.invalid_hint`, its
  `field` `"searchable"`.
- An image with no `alt`: `document.missing_field`, its `field` `"alt"`.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". A document naming `image`, `divider` or `link` answers
`document.unknown_type` at `d2e2d94`, and a `format` of `date`, `time` or
`datetime` answers `document.unknown_format`; this entry admits each. It also
adds a refusal, the other mark the README names as sufficient: a numeric
format's bound that is not a number is admitted at `d2e2d94`, and this entry
refuses it.

### What is unchanged

Every existing type keeps its fields, its findings and its responses, but for
the fields this entry adds to `text`, `text_question` and `choice_question`
and the bound refusal above. A field a type does not name is dropped at admit
with no finding, as before; a document that writes one of the fields this
entry names on a type that did not name it until now, at `d2e2d94` had it
dropped, and now has it read. The messages of `document.unknown_type` and
`document.unknown_format` name the types and the formats this version knows,
as each does at `d2e2d94` (the private `node_findings/3` in
`lib/riddler/screens/document.ex` and `format_findings/1` in
`lib/riddler/screens/type/text_question.ex`), so their lists name the
additions; each finding's code, `field` and `element_key` are unchanged. The
diagnostics keep their two lists. The body of a document carries no markup,
no client function and no client data model: every template renders to plain
text, and a URL is data a renderer reads. `type` stays an open string in the
schema. The runtime dependencies stay `predicator` and `solid`, and the URL
rule and the formats use the standard library. Renderers own `style`, the
hints and everything else about presentation. The vocabulary is the record's:
`responses`, `context`, `outcome`, `writes`, `elements` (and `nodes` in a
version 1 document), `element_key`, and a question owns its `answer_options`.

### What this does not decide

- Layout: a group, a row, alignment, weight or spacing, and any container
  type beyond `variant`.
- Which renderer draws what for a hint, the default size of an image, and
  whether a link opens in the same view.
- A bound that is relative to the day of resolution (a birth date not in the
  future, written as such), a bound read from `context`, and a numeric `min`
  above its `max`.
- A `description` on an option read from `context`, an option image or icon,
  and a `condition` on an option.
- Whether `step` is ever checked against a response, and a `step` for the
  date and time formats.
- A URL scheme beyond the table, a media type beyond the four, and a bound
  beyond 65,536 bytes.
- Named sets of types a client advertises, and a check written by the author
  on a question; each is another record's.

---

## Amendment, 2026-11-24: a question's `checks`, conditions its author writes and the host's validation evaluates

Status: accepted (2026-11-26, riddler 0.9.0)

Recorded 2026-11-24, bead rd-t1ap. That a question may carry checks its
author writes as predicator conditions, evaluated in the host like the rest
of response validation, was ruled by the operator, 2026-11-24. That a check
whose condition cannot be decided raises no finding and is reported in the
diagnostics was ruled by the operator, 2026-11-24. The rest - the field and
its entries, which elements take it, the author's code and its namespace,
what admission refuses, when a check is evaluated, the finding a failing
check raises, the order of the findings, the diagnostics entry, and where
today's date comes from - is this entry's own, written 2026-11-24 at
`proposed`.

Every cite below of the package as it stands is read at `3d5085f`, and every
cite of the condition evaluator is of predicator 9.4.1, the version
`mix.lock` resolves at `3d5085f`. The code half is a separate request;
nothing below is citable from `lib/`, `priv/` or `corpus/` until it lands,
so what it adds is described here, not cited. The `date` format the worked
examples use is the amendment above of this date headed "`image`, `divider`
and `link`, the URL rule, the date and time formats, the hints and an
accessible label", also at `proposed`. ADR-0005 carries the companion
amendment of the same date, headed "a presented screen's diagnostics may
carry `undecidable_checks`", for what of this crosses the wire.

A document that declares no `checks` is admitted, validated and resolved
exactly as at `3d5085f`, finding for finding and diagnostic for diagnostic.

### What the record now decides

**A question may carry `checks`, a list of conditions its response has to
satisfy.** Every question type takes it: `text_question`,
`choice_question`, `boolean_question` and `secret_question`. `checks` is
optional. It is a JSON array, and each entry is an object of three fields,
each required:

| Field | What it is |
|---|---|
| `condition` | a predicator condition, in the language an element's `condition` is written in; the check passes where it evaluates true |
| `code` | the code of the finding the check raises where it fails, written by the author |
| `message` | what the author says a failing check tells the visitor: a plain string in one language, not a template, rendered by nothing and interpolating nothing, as a value in a question's `messages` is |

A field of an entry that this table does not name is dropped at admit with
no finding, as a field an element's type does not name is. An empty list is
admitted and checks nothing. The entries are read in the order the list
gives them.

**No element but a question takes `checks`.** A `heading`, a `text`, an
`image`, a `divider`, a `link`, a `button` or a `variant` carrying `checks`
is refused at admit. This is an exception to the record's rule that a field
a type does not name is dropped with no finding, and it is one on purpose:
an author who writes a check expects a response to be held to it, and a
check dropped without a word is a check that never runs and says nothing.
A `variant`'s candidates are elements of their own, and a question among
them carries its own `checks`.

**The author's code is in the `check.` namespace.** A `code` is a string of
two or more segments joined by `.`, the first `check` and each after it
matching `[a-z][a-z0-9_]*`: `check.emails_differ` is one, and
`check.birth_date.future` another. The codes this package raises begin
`document.`, `template.`, `response.` or `submit.` (every finding code
raised in `lib/` at `3d5085f`), and this package raises no code beginning `check.`
itself, now or in a later release. So an author's code never collides with
one of the package's, and a host tells an author's finding from the
package's by the prefix alone. Two checks on one question may not carry the
same code, so that a finding and a diagnostics entry each name one check;
two questions may, as two choice questions may offer the same option value.

**A check's condition is compiled at admit, and one that does not compile
is the document's defect.** `validate/1` compiles each check's condition as
it compiles an element's condition (the private `compile_condition/2` in
`lib/riddler/screens/document.ex` at `3d5085f`). What it refuses, each
finding's `field` `"checks"` and its `element_key` the key of the element
carrying them:

| What the document wrote | Finding |
|---|---|
| `checks` on an element that is not a question | `document.invalid_check`, one finding |
| `checks` that is not a list | `document.invalid_check`, one finding |
| an entry that is not an object | `document.invalid_check`, one per such entry |
| an entry with no `condition`, no `code` or no `message` | `document.invalid_check`, one per field missing |
| a `code` that is not a string in the `check.` shape | `document.invalid_check` |
| a `message` that is not a string, or is the empty string | `document.invalid_check` |
| a `code` an earlier entry on the same question carries | `document.invalid_check`, on the later entry |
| a `condition` that is not a string | `document.invalid_condition`, no `position` |
| a `condition` that does not parse | `document.invalid_condition`, its `position` the place the compiler gave, as for an element's condition |
| a `condition` that names a secret question's response, `responses.<key>` or a path under it | `document.secret_reference`, as for an element's condition |

`document.invalid_check` is the one new code. The two reused codes keep
their meaning, a condition that does not parse and a read of a secret's
response, and their `field` `"checks"` is what tells a host the condition is
a check's and not the element's own. Each message names the entry by its
place in the list, counting from one, and by its code where the entry
carries a string one; the messages are the code half's, in the register of
the existing findings. The findings come in list order, and within one
entry in the order of the table. `document.secret_reference` is raised once
per entry and per secret question that entry's condition names, however many
times it names it, as for an element's condition, so two checks naming one
secret question raise two findings; its message names the entry by its
place and code, as `document.invalid_check`'s does, and the secret
question's key, which is not a secret.

**A check reads `responses` and `context`, and never a secret's response.**
A check's condition is evaluated against the root an element's condition is
evaluated against: `"context"` and `"responses"`, with the response of every
secret question the document declares removed (the private `reading/2` in
`lib/riddler/screens.ex` at `3d5085f`). A name outside those two is a name
the root does not carry. A check that names a secret question's response is
refused at admit, as above; in a document no one validated it reads a root
that does not carry that response, so it is undecidable, and it is never
decided against a secret's value. A check on a secret question therefore
reads neither that question's own response nor any other secret's, and may
read the rest. A check reads a response as the visitor sent it: the built-in
checks set the whitespace around a text response aside, and a check does not
unless its condition says so, with predicator's `trim`.

**Today is the host's.** This package reads no clock of its own. A check
that compares a response with today's date reads that date from `context`,
where the host put it; the worked examples read `context.today`, a string in
the `date` format, `YYYY-MM-DD`, which is the host's to compute in whatever
time zone it serves the visitor in. A root that does not carry it leaves
such a check undecidable.

**Response validation evaluates a question's checks after its built-in
checks, over the shown elements only.** `validate_screen/3,4` reads the
screen resolved against the root it was given, as the amendment above
headed "the screen validated is the screen shown" decides, so a question a
condition hid, or a candidate that did not win its `variant`, has none of
its checks evaluated. For each shown question, in document order:

1. The built-in checks run as at `3d5085f`. A question they raise a finding
   on answers that finding, and none of its checks is evaluated: there is
   one finding per failing element, as the `validate_screen/3` documentation
   in `lib/riddler/screens.ex` says at `3d5085f`, and a check is never asked
   about a response that is already the wrong shape or out of its bounds.
2. A question whose own response is nothing answered has none of its checks
   evaluated. Nothing answered is what its type's built-in checks read as
   such: absent or `null`; for a text or a secret question, a string that is
   empty or only whitespace (the private `blank?/1` in
   `lib/riddler/screens/validation.ex` at `3d5085f`); for a choice question,
   nothing selected under its `select` (the private `nothing_selected?/2`
   there). A blank response is `required`'s business alone, as it is not a
   format's. It is read from the root the host passed, as the built-in
   checks read it.
3. Otherwise its checks are evaluated in list order. A check whose condition
   evaluates true passes. The first whose condition evaluates false raises
   the finding below, and no check after it is evaluated. A check whose
   condition is undecidable raises nothing, and the next is evaluated.

A check's condition is decided exactly where an element's condition is:
where the evaluator answers `{:ok, true}` or `{:ok, false}` (the private
`evaluate/4` in `lib/riddler/screens.ex` at `3d5085f`). Every other answer -
a name the root does not carry, a key missing from a map it holds, operands
of types an operator does not compare, an evaluation error, a value that is
not a boolean - leaves it undecidable, and so does a condition that does
not compile, in a document no one validated; `validate/1` is where an author
is told of that.

In a document no one validated, resolution and validation read only the
well-formed part of `checks`. A `checks` that is not a list is read as no
checks; an entry that is not an object, or whose `condition`, `code` or
`message` is absent or is not a string, is skipped. A skipped entry is
neither evaluated nor reported: it raises no finding and puts no entry in
the diagnostics, so every value a check's finding or a diagnostics entry
carries is a string the document wrote. Every such defect is refused by
`validate/1`, as the table above says, and that is where an author is told
of it. An entry whose strings are all there but whose `code` is not in the
`check.` shape, or repeats an earlier entry's, is read as written.

The per-button opt-out covers checks as it covers every other check: a press
through a button declaring `validates` as `false` answers `:ok` and
evaluates no check (the private `opted_out?/2` in
`lib/riddler/screens/validation.ex` at `3d5085f`).

**A failing check raises one finding, and the finding carries no
response.**

| Field | Value |
|---|---|
| `code` | the check's `code`, as written |
| `message` | this package's own sentence, naming the question by its rendered label, as every response finding does, and the check by its code; it quotes no response and not the condition |
| `field` | `"checks"` |
| `element_key` | the question's key |
| `position` | `nil` |
| `author_message` | the check's `message`, as written |

`message` stays the package's engineering sentence and the author's text
rides beside it as `author_message`, as the amendment above of 2026-11-18
decides for `messages`; where a finding is shown to a visitor, a renderer
shows `author_message` where it is a string. A question's `messages` keys
only the codes its type raises (the module attribute `@codes` in
`lib/riddler/screens/messages.ex` at `3d5085f`), and a check's code is not
among them: a check carries its own text, and `document.unknown_message_code`
still refuses a `messages` key a type does not raise. Nothing on the finding
is read from a response, so no finding a check raises carries a response, a
secret question's or any other.

**The order of the findings.** The `response.undecidable` findings come
first, as at `3d5085f` (`validate/5` in `lib/riddler/screens/validation.ex`),
then one finding per failing question in document order: its built-in
finding where it has one, and otherwise its first failing check's. A check's
finding sits at its question's place among the others; the check findings
are not a block of their own.

**An undecidable check raises no finding and is reported in the
diagnostics.** Resolution reads a shown question's checks for one purpose,
to report those the root does not decide; it raises nothing and hides
nothing by them. For each shown question whose own response is not nothing
answered, by step 2 above, each check whose condition the reading root does
not decide is reported in a third list of the diagnostics,
`undecidable_checks`, one entry per check:

| Key | Value |
|---|---|
| `key` | the question's key |
| `code` | the check's `code`, as written |
| `condition` | the check's `condition`, as written |

The entries are in document order, and a question's in the order of its
`checks`. Resolution reads every check of such a question, whether or not
response validation would reach it: the list is what the root could not
decide, as `undecidable_conditions` is, and not what a validation set aside.
No entry carries a response. `undecidable_checks` is a key of the
diagnostics exactly when it holds an entry. Diagnostics that would hold none
carry `missing_variables` and `undecidable_conditions` alone, the shape of
`Riddler.Screens.Resolved`'s `diagnostics` type at `3d5085f`, so a document
with no check, and a screen none of whose checks went undecided, resolves
byte for byte as before. The list is on what `resolve/2` and
`resolve_screen/3` answer, and so on what `Riddler.Journey.present/3`
answers. `validate_screen/3,4` answers `:ok` or its findings, its shape
unchanged; a host reads the report for the root it validated with by
resolving that screen with that root, as it does to present the screen
again.

This is how an undecidable condition is reported, and not how validation
treats one. An element's undecidable condition is `response.undecidable` at
validation, because whether the element was asked at all is in doubt, and
answering `:ok` would accept a submission no one checked (the amendment
above headed "the screen validated is the screen shown", under "An
undecidable condition is a finding"). A check's question was asked, and its
response passed every built-in check; what is in doubt is a rule its author
wrote over other values, and by the ruling above it holds the visitor at the
screen only where the root decides it false.

**A resolved question carries no `checks`.** Resolution leaves a shown
question without its `checks`, as without its `condition`: both are what the
host decides with, and neither is handed to a client as part of the
question. An undecided check's `code` and `condition` do reach a client, in
the diagnostics entry above, as an undecidable element condition's
`condition` does in `undecidable_conditions` at `3d5085f`. A resolved
question is otherwise as before.

**The schema step: none.** `priv/schemas/screen-document.schema.json` types
the fields every element shares and no field a type names, and `checks` is a
field the question types name: it is carried through untouched to the
document checks, as `messages` is, and the schema does not move.

### Typespecs

A contract for the code half, as the record's own typespecs are. An admitted
check is atom-keyed, as an admitted option is.

```elixir
@type check :: %{condition: String.t(), code: String.t(), message: String.t()}

# Added to each question type: optional(:checks) => [check()]

@typedoc "A check the root could not decide, and the question carrying it."
@type undecidable_check :: %{key: term(), code: String.t(), condition: String.t()}

@typedoc "What resolution reports without refusing."
@type diagnostics :: %{
        required(:missing_variables) => [missing_variable()],
        required(:undecidable_conditions) => [undecidable_condition()],
        optional(:undecidable_checks) => [undecidable_check()]
      }
```

### Worked examples

These are from patron registration, a visitor becoming a library patron,
the example world the repository names for new teaching text. A version 2
screen whose questions carry checks:

```json
{
  "key": "patron_contact",
  "title": "How we reach you",
  "elements": [
    {
      "type": "text_question",
      "key": "reminder_email",
      "label": "Email for due-date reminders",
      "format": "email",
      "required": true
    },
    {
      "type": "text_question",
      "key": "reminder_email_again",
      "label": "Type the email again",
      "required": true,
      "checks": [
        {
          "condition": "responses.reminder_email_again == responses.reminder_email",
          "code": "check.emails_differ",
          "message": "The two email addresses do not match."
        }
      ]
    },
    {
      "type": "text_question",
      "key": "birth_date",
      "label": "Date of birth",
      "format": "date",
      "required": true,
      "checks": [
        {
          "condition": "trim(responses.birth_date)::date <= context.today::date",
          "code": "check.birth_date_in_future",
          "message": "A date of birth cannot be in the future."
        }
      ]
    },
    {
      "type": "text_question",
      "key": "holds_requested",
      "label": "How many holds would you like to place now?",
      "format": "integer",
      "min": 0,
      "checks": [
        {
          "condition": "responses.holds_requested::integer <= context.branch.max_holds",
          "code": "check.too_many_holds",
          "message": "This branch takes fewer holds at a time."
        }
      ]
    },
    {
      "type": "button",
      "key": "contact_next",
      "label": "Continue",
      "outcome": "contact_submitted"
    }
  ]
}
```

The second check compares dates: `::date` reads a `YYYY-MM-DD` string as a
date, and predicator compares two dates chronologically (`cast/2` in
`lib/predicator/cast.ex` and the private `compare_values/3` in
`lib/predicator/evaluator.ex`, predicator 9.4.1). The third reads the
response as an integer, because a typed number arrives as the text the
visitor typed or as the number a client decoded, and predicator compares a
string with a number as undecidable, not as false.

Validated with `validate_screen(document, "patron_contact", root)`, where
the root's `"context"` is
`{"today": "2026-11-24", "branch": {"name": "Riverside", "max_holds": 5}}`:

- With `"reminder_email"` and `"reminder_email_again"` both
  `"ada@example.com"`, `"birth_date": "1990-04-17"` and
  `"holds_requested": "3"`, the answer is `:ok`.
- With `"reminder_email_again": "ada@exmaple.com"`, the one finding is
  `check.emails_differ`, its `field` `"checks"`, its `element_key`
  `"reminder_email_again"`, its `author_message` `"The two email addresses
  do not match."` and its `position` `nil`. Its `message` names "Type the
  email again" and the code, and neither address.
- With `"birth_date": "2031-04-17"`: `check.birth_date_in_future`. With
  `"17/04/1990"`: `response.format`, its `field` `"format"`, and the check is
  not evaluated. With no birth date at all: `response.required`, and the
  check is not evaluated.
- With `"holds_requested": "7"`: `check.too_many_holds`. With `"-1"`:
  `response.out_of_range`, its `field` `"min"`, and the check is not
  evaluated. With no response to it, the question being optional: nothing,
  and the check is not evaluated. With `" 7"`, a space before the digits:
  the `integer` format sets the space aside and passes it, the cast does not
  read it, and so the check is undecidable: no finding, and an entry in
  `undecidable_checks`.
- With all three failing at once - `"ada@exmaple.com"`, `"2031-04-17"` and
  `"7"` - the findings are `check.emails_differ`,
  `check.birth_date_in_future` and `check.too_many_holds`, in that order,
  the order of their questions.
- Pressed through a button declaring `validates` as `false`, any of these is
  `:ok`, and no check is evaluated.

A check the root does not decide. With a `"context"` that carries neither
`"today"` nor `"branch"`, and responses carrying
`"reminder_email_again": "ada@example.com"` with no `"reminder_email"`,
`"birth_date": "2031-04-17"` and `"holds_requested": "7"`,
`validate_screen/3` answers one finding, `response.required` on
`"reminder_email"`, and nothing for the three checks, none of which the root
decides. `resolve_screen(document, "patron_contact", root)` answers, for the
same root, these diagnostics:

```elixir
%{
  missing_variables: [],
  undecidable_conditions: [],
  undecidable_checks: [
    %{
      key: "reminder_email_again",
      code: "check.emails_differ",
      condition: "responses.reminder_email_again == responses.reminder_email"
    },
    %{
      key: "birth_date",
      code: "check.birth_date_in_future",
      condition: "trim(responses.birth_date)::date <= context.today::date"
    },
    %{
      key: "holds_requested",
      code: "check.too_many_holds",
      condition: "responses.holds_requested::integer <= context.branch.max_holds"
    }
  ]
}
```

With no responses at all, as when the screen is first presented, every
question is nothing answered, no check is read, and the diagnostics carry
no `undecidable_checks`.

Things an author might write, and what `validate/1` says of each:

- `checks` on the button `"contact_next"`: `document.invalid_check`, its
  `field` `"checks"` and its `element_key` `"contact_next"`.
- The first check's `code` as `"emails_differ"`, or as `"response.format"`:
  `document.invalid_check`; a code is in the `check.` namespace.
- Its `condition` as `"responses.reminder_email_again =="`:
  `document.invalid_condition`, its `field` `"checks"`, with the place the
  compiler gave.
- A second check on `"holds_requested"` also coded `check.too_many_holds`:
  `document.invalid_check` on the second.
- A check with no `message`: `document.invalid_check`. A `message` written
  `"{{ context.branch.name }} takes fewer holds"` is admitted and is not a
  template: the visitor is shown the braces as written.
- On a screen that also asks a secret question `"library_pin"`, a check
  whose condition reads `len(responses.library_pin) >= 4`:
  `document.secret_reference`, its `field` `"checks"`.

### Which sentences this supersedes

- The amendment above of 2026-11-18 says of `author_message` that "It is set
  on exactly one kind of finding": a finding response validation raises
  where the question's `messages` carries its code. It is now set on a
  second, the finding a failing check raises, from the check's `message`.
  The same sentence is in the `Riddler.Finding` moduledoc, its
  `:author_message` bullet in `lib/riddler/finding.ex` at `3d5085f`, which
  also says the value is taken from the question's `messages`; the code half
  amends that bullet to name a check's finding and its `message`.
  `priv/schemas/finding.schema.json` describes `author_message` as the text
  the author set for the finding's code on the question, and that
  description is read as covering a check's `message`, which is such a
  text.
- The diagnostics are `missing_variables` and `undecidable_conditions` in
  the amendment above headed "the screen validated is the screen shown",
  under "A single-screen call returns its diagnostics", and in the
  `Riddler.Screens.Resolved` documentation at `3d5085f`; they keep those two
  lists and carry `undecidable_checks` beside them where it holds an entry.
  `resolve/2` and `resolve_screen/3` still answer the same shape.
- The amendment above of this date leaves a bound relative to today and a
  bound read from `context` undecided, and "a check written by the author on
  a question" to another record. This entry decides that such a bound is
  written as a check, and `min` and `max` stay the literals that amendment
  holds to their format's shape.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". At `3d5085f` a `checks` on any element is a field its type does not
name, dropped at admit, and a response passing every built-in check is
`:ok`; this entry reads it on a question and refuses a response a check
decides false. It also adds refusals, the other mark the README names as
sufficient: a `checks` on an element that is not a question, and a
malformed one on a question, are admitted at `3d5085f` and refused here.
Both changes reach a host on riddler 0.8.0 whose documents already carry a
`checks` key, which 0.8.0 drops on every element: a well-formed one on a
question is now enforced, and any other is now refused. The code half's
changelog fragment names both, so the release notes tell such a host.

### What is unchanged

An element's `condition` and what resolution and validation do with it,
`response.undecidable` included. Every built-in check, its codes, its
fields and its messages; a question's `messages` and the codes it may key.
`validate_screen/3,4`'s arguments and answers, and the per-button opt-out.
`resolve/2` and `resolve_screen/3` answer the two lists they answer at
`3d5085f` wherever no check goes undecided. A resolved question's fields.
`Riddler.Finding` gains no field. The runtime dependencies stay `predicator`
and `solid`, and a check is a predicator condition and nothing else: not a
template, not a function a host passes, not a call out of the package. The
package reads no store, process, clock or transport for it. The vocabulary
is the record's: `responses`, `context`, `outcome`, `writes`, `elements`
(and `nodes` in a version 1 document), `element_key`, and a question owns
its `answer_options`.

### What this does not decide

- A check on a button, on a screen or on a document, and a check over
  several questions as one unit: a check is a question's, and its finding
  names that question.
- A severity: a check that is decided false holds the visitor at the screen,
  and there is no check that warns without holding.
- A check evaluated in a client, or handed to one.
- A `message` in more than one language.
- Whether a condition, an element's or a check's, may read the evaluator's
  own clock. predicator 9.4.1 carries a `Date.now()` function and relative
  dates such as `3d ago` among what it evaluates by default (its
  `builtin_providers/0` in `lib/predicator/functions/provider.ex`), and this
  package evaluates a condition with those defaults (the private `evaluate/4`
  in `lib/riddler/screens.ex` at `3d5085f`). The worked examples read today
  from `context`, and a later record decides whether the evaluator's clock
  is refused.

---

## Amendment, 2026-11-26: a text question's `step` that is not a number is refused whatever the format

Status: accepted (2026-11-26, riddler 0.9.0)

Recorded 2026-11-26, bead rd-d3jo. That a `step` that is there and is not a
number is refused at admit whatever the format was ruled by the operator,
2026-11-26. The rest - the wording below, and that a number at or below zero
under a format that does not read it stays unrefused - is this entry's own,
written 2026-11-26 at `proposed`.

The amendment above headed "`image`, `divider` and `link`, the URL rule, the
date and time formats, the hints and an accessible label" says, in its
paragraph on `style` and `step`, that a `step` "with any other format, or
none, ... is a field nothing consults, as a `pattern` is without its format,
and raises nothing". That held for a `step` of any kind, a string included.
Its companion in ADR-0005, of the same date, types the presented question's
`"step"` as a number (`priv/schemas/presented-answer.schema.json`, the
`element` definition's `step` for a `text_question`, at `df24063`), and resolution carries a
`step` to the resolved and presented question as the document wrote it. So a
document whose email question carried a string `step` was admitted, and the
answer it presented did not validate against that schema. No published
version carries `step`, so the narrowing below reaches no admitted document
of a release.

### What the record now decides

- A `text_question`'s `step` that is there and is not a number is
  `document.invalid_step`, its `field` `step`, whatever the format, and with
  none. A string, a boolean and `null` are each not a number.
- With the `integer` or `number` format the rules are as the amendment above
  states them: with `integer` an integer above zero, a number with no
  fractional part counting as one, and with `number` a number above zero.
- With any other format, or none, a `step` that is a number raises nothing,
  whatever its value, zero and below included, and is carried to the
  resolved and presented question as written. Nothing reads its value there.
- Response validation does not read `step`, as before.

The code half is the private `step_findings/1` in
`lib/riddler/screens/type/text_question.ex`, in the request that carries this
entry, cited by anchor alone.

This supersedes, in the amendment above, the clause of its `style` and
`step` paragraph that reads "with any other format, or none, it is a field
nothing consults, as a `pattern` is without its format, and raises nothing",
where the `step` is not a number; and two table rows, each where it names a
`step` that is not a number under another format, or none:

- in the hints table, "| `text_question` | `step` | a number, as above | as
  above: `document.invalid_step` | none |", whose refusal now also covers a
  `step` that is not a number, whatever the format;
- in the finding codes table, the `document.invalid_step` row's "a `step`
  with a numeric format that is not a number above zero, or with `integer`
  not an integer", to which "a `step` that is not a number, whatever the
  format" is added.

### Why an amendment and not a note

`docs/adr/README.md` names a new refusal as sufficient for an Amendment, and
this entry adds one: a string `step` on an email question is admitted with
no finding by the amendment above, and this entry refuses it.

### What is unchanged

A document that carries no `step` is admitted, validated, resolved and
presented as before. Every other finding, field and response of a
`text_question` is unchanged, and so is ADR-0005's companion amendment,
which already types the presented `step` as a number. The finding code is
the one the amendment above names; no code is added.

### What this does not decide

- Whether `step` is ever checked against a response, and a `step` for the
  date and time formats, as the amendment above leaves them.

---

Noted 2026-11-26, bead rd-8yzh. Two notes by addition on the amendment above
headed "the children of a screen are `elements`, as `schema_version` 2", read
against `main` at `fde4a57`, the commit tagged `v0.9.0`, and at `d2e2d94`, the
commit tagged `v0.8.0`.

**What the screen document schema types, by version.** The amendment says,
under "One screen document schema describes both versions", that "A screen
and an element each type `elements` and `nodes` as a list of elements", and
that "The schema makes neither key required nor forbidden by the value of
`schema_version`". Neither sentence holds as written at either commit. The
code half kept riddler 0.7.0's answers for a version 1 document and for a
version this package does not implement (`43743a4`, "Keeps 0.7.0 answers for
version 1 and others", and `413c7e6`, "Agrees schema and admission at every
version", both in `v0.8.0`), and at both commits
`priv/schemas/screen-document.schema.json` and admission (the module
attribute `@spellings` and the private `spelling/2` and `held/2` in
`lib/riddler/screens/document.ex`) agree on this:

- `nodes` is a list of elements on a screen and on an element at every
  version.
- `elements` is a list of elements wherever a document is read from
  `elements`: at version 2, and at a version this package does not implement
  when none of its screens carries `nodes`. Wherever a document is read from
  `nodes` - version 1, a document declaring no version, and a version this
  package does not implement when any of its screens carries `nodes` -
  `elements` is a key nothing reads, of any value, as 0.7.0 dropped it. A
  version 1 screen or `variant` carrying it is still refused by
  `document.other_version_spelling`, the value unread.
- At a version this package does not implement, a document any of whose
  screens carries `nodes` is held to `nodes` on every screen: that is where
  the schema makes a key required by the value of `schema_version`. Such a
  document is still `document.invalid_schema_version` once admitted.
- The typing at version 2 is held in a second definition,
  `element_version_2`, beside `element`, through conditionals on
  `schema_version` at the top of the schema.

The rest of that paragraph holds at both commits: a screen requires one of
the two keys, the definition `node` is named `element`, `schema_version` is
typed an integer and its description names the two versions and the key each
spells, a document whose screen or container carries the other version's key
in the shape the schema gives it is a document refused by
`document.other_version_spelling`, and the schema's description still says
"schema-valid means admitted".

**The `validate_screen` worked example's root.** The amendment's last worked
example validates with a root whose `"responses"` holds `"reminder_email":
"ada-at-example"`, and says either form answers one finding,
`response.format`. Read that root as the resolve example's root, its
`"context"` `{"returning": "yes", "first_name": "Ada", "age": 34}`, with that
response added; so read, either form answers exactly that one finding, its
`field` `"format"` and its `element_key` `"reminder_email"`, at both commits.
A root carrying the response and no `"context"` leaves the conditions of
`welcome_back` and `card_notice_child` undecidable and answers
`response.undecidable` for each before the `response.format`, as the
amendment above headed "the screen validated is the screen shown" decides.

Nothing above is changed, and this note decides nothing new: it states what
the code half already on `main` does.

---

Noted 2026-11-26. The four amendments above headed "the children of a screen
are `elements`, as `schema_version` 2", "`image`, `divider` and `link`, the
URL rule, the date and time formats, the hints and an accessible label", "a
question's `checks`, conditions its author writes and the host's validation
evaluates" and "a text question's `step` that is not a number is refused
whatever the format" move from `proposed` to `accepted`, each Status line
flipped in place and nothing else in them reworded. The record's own Status
stays accepted, and its row in `docs/adr/README.md` is unchanged. The flip was
decided by the conductor under a standing consent, 2026-11-26.

**The children of a screen are `elements`, as `schema_version` 2.** It
shipped in riddler 0.8.0, the commit tagged `v0.8.0` (`d2e2d94`) and
published on Hex; its code half is `71c651d` (version 2 admitted, the other
version's key refused, the code surface renamed), `43743a4` and `413c7e6`
(0.7.0's answers kept for version 1 and other versions, the schema and
admission agreed), `69921a2` (the data form spelled `elements` and
`element_key`), and `cae4a0b` and `370ac23` (the upgrade task and its pure
function). It was re-verified at the tag and again at `fde4a57`, every cite
re-located by anchor. What was read:

- `Riddler.Screens.Document.validate/1` raises
  `document.other_version_spelling`, its `field` the key refused and its
  `element_key` the screen's or the variant's, for each case the worked
  examples list, and nothing for what sits under the refused key; a
  `schema_version` of `3` is `document.invalid_schema_version`, its
  `element_key` `nil`, its message naming 1 and 2; `2.0` is version 2.
- A screen of the admitted struct carries its children as `elements`, and
  `schema_version` as the document declared it. `Riddler.Screens.resolve/2`
  keeps that `schema_version`, and the worked example's version 2 form, its
  version 1 form and its form with no `schema_version` resolve to the same
  screen.
- `Riddler.Finding` carries `:element_key` and no `:node_key`;
  `Riddler.Screens.Type.element/0` stands where `node_t/0` stood;
  `finding.schema.json` names and requires `element_key`; the corpus case
  schema describes an expected finding by `code`, `field` and `element_key`;
  `encode_findings/1` in `lib/riddler/corpus.ex` writes those three; and
  `corpus/screens/admit.json` holds the refusal in both directions beside the
  version 1 cases.
- `Riddler.Screens.upgrade/1` rewrites the worked example's version 1 form,
  with or without its `schema_version`, to exactly its version 2 form, and
  `mix riddler.upgrade` rewrites a file holding a version 1 document as
  version 2, its `schema_version` and the `nodes` of each screen and
  `variant` and nothing else.
- `test/packaging_test.exs` still holds `priv/schemas/` to one document
  schema. From riddler 0.9.0 the package also ships
  `priv/authoring/screen-authoring.schema.json` (`df24063`), the schema an
  authoring tool validates a document against while it is written; it sits
  outside `priv/schemas/`, its own description says the transport schema
  stays the contract for carrying a document, and the amendment's sentence
  is read as being about that transport schema.
- The two sentences on what the schema types are superseded by the code half
  above, as the note of this date above says, and the
  `validate_screen` worked example is read with the root that note gives.

**`image`, `divider` and `link`, the URL rule, the date and time formats, the
hints and an accessible label.** It shipped in riddler 0.9.0, the commit
tagged `v0.9.0` (`fde4a57`) and published on Hex; its code half is `2e2539a`
(the image and the URL rule), `3d5085f` (the divider, the link and a text's
`style`), `2c910de` (`chips`, `searchable` and an option's `description`),
`7ef91cc` (the accessible label and description), `88afa89` (the date and
time formats and `document.invalid_bound`) and `e03898d` (`style` and `step`
on a text question). It was re-verified at the tag. What was read:

- The worked screen is admitted, and resolves for the branch root as the
  amendment says; with the photo URL an `http:` URL, absent, or a `data:`
  URL, `branch_photo` is absent and `missing_variables` holds its entry with
  the path and not the value. A winner dropped for its path leaves its
  `variant` resolving to nothing.
- Every validation listed answers as written, and every thing an author might
  write answers the finding listed, its `field` and its `element_key`; each
  hint the table types answers its code when it is not a string, or for
  `searchable` not a boolean; a `data:` image of 65,534 bytes is admitted
  and one over 65,536 is not; a `//` or `/\` start, `http:`, `javascript:`
  and whitespace are refused; no `invalid_url` message quotes a payload.
- `2026-11-24T16:30:00Z` and `2026-11-24T09:30:00-07:00` compare equal, a
  lower-case `z` and a fraction of a second are `response.format`, and a
  `time` written `HH:MM` equals `HH:MM:00`.
- An option read by `answer_options_from` carries its `value` and `label`
  alone. The screen document schema gains `accessible_label` and
  `accessible_description` on `element`, untyped, and nothing else since
  `d2e2d94`.
- Its sentence on a `step` under another format, or none, "it is a field
  nothing consults, as a `pattern` is without its format, and raises
  nothing", and the two table rows the amendment of 2026-11-26 names, are
  superseded where the `step` is not a number by that amendment, accepted in
  this request: such a `step` is `document.invalid_step` whatever the format
  (`5fd1a4c`). A `step` that is a number under another format, `-1`
  included, still raises nothing.

**A question's `checks`, conditions its author writes and the host's
validation evaluates.** It shipped in riddler 0.9.0 (`fde4a57`); its code
half is `80c98cd`. It was re-verified at the tag. What was read:

- Every validation of the `patron_contact` screen answers as written: the
  check's finding carries the author's code, `field` `"checks"`, the
  question's `element_key`, `position` `nil` and the check's `message` as
  `author_message`, and a message naming the question's label and the code
  and no response; the built-in finding wins over a check, a blank response
  reads no check, the three failing checks come in question order, and a
  press through a button declaring `validates` as `false` is `:ok`.
- The undecided root answers `response.required` alone, and
  `resolve_screen/3` reports the three `undecidable_checks` entries in
  document order; with no responses the diagnostics carry the two lists
  alone; `" 7"` passes the format and leaves its check undecidable.
- Every thing an author might write answers the finding listed, its `field`
  `"checks"`; a resolved question carries no `checks`.
- `Riddler.Finding`'s `:author_message` bullet names a check's finding, as
  the amendment's "Which sentences this supersedes" says the code half would;
  nothing in `lib/` raises a code beginning `check.`; `mix.lock` resolves
  predicator 9.4.1.

**A text question's `step` that is not a number is refused whatever the
format.** It shipped in riddler 0.9.0 (`fde4a57`); its code half is
`5fd1a4c`, the private `step_findings/1` in
`lib/riddler/screens/type/text_question.ex`. A string `step` under `email`,
and a `null` or a boolean `step` with no format, are `document.invalid_step`,
its `field` `"step"`; a number under another format is admitted; `2.0` with
`integer` and `0.5` with `number` are admitted; the presented answer's schema
types `step` a number.

Three sentences are read, not changed:

- **Their own status.** Each amendment's opening paragraph calls its own part
  written "at `proposed`". It was written so; it now reads accepted, by this
  note.
- **What is described and not cited.** Each says nothing it adds is citable
  from `lib/`, `priv/` or `corpus/` until the code lands, and the step
  amendment cites its code half by anchor alone. All of it has landed, at the
  commits above.
- **ADR-0001's corpus sentences.** The elements amendment leaves ADR-0001's
  sentences on comparing a corpus finding by `node_key` unamended; the note
  of this date at the foot of ADR-0001 reads them by `element_key`.

The notes above that read any of the four stand under the acceptance.

---

## Amendment, 2026-12-01: a key or a check's code that ends in a newline is not in its shape

Status: accepted (2026-12-02, riddler 0.10.0)

Recorded 2026-12-01, bead rd-duz0. That a key or a check's code ending in a
newline is refused, where riddler 0.9.0 admitted one, was ruled by the
operator, 2026-11-30. The rest - the wording below, and that the refusal
reuses the two finding codes these shapes already raise - is this entry's
own, written 2026-12-01 at `proposed`.

The record says a key "matches `[a-z][a-z0-9_]*`" (the paragraph opening
"Every node has a `key`"), and the amendment above headed "a question's
`checks`, conditions its author writes and the host's validation evaluates"
says a check's `code` is `check` and one or more segments "matching
`[a-z][a-z0-9_]*`". Read as a whole-string match, neither admits a trailing
newline. The code half of each, up to and including riddler 0.9.0, anchored
its pattern at an end that also matches just before a final newline, so a
key such as `account_heading` followed by a newline, and a code such as
`check.emails_differ` followed by one, were admitted and carried as written,
newline included. The Note of 2026-10-20 already reads an option's `value`
as held to the key pattern "anchored at the string's end"; a key and a code
were not.

### What the record now decides

- A screen's or an element's `key` that ends in a newline is not in the key
  shape. It is `document.invalid_key`, its `field` `key` and its
  `element_key` the key as written, as for any other key out of the shape.
- A check's `code` that ends in a newline is not in the `check.` shape. It is
  `document.invalid_check`, its `field` `checks` and its `element_key` the
  question's, as for any other code out of the shape (the row "a `code`
  that is not a string in the `check.` shape" of that amendment's table).
- The authoring schema's `pattern` for a key and for a check's `code` is
  the same source the runtime matches with, and it refuses a trailing
  newline under both readings: the runtime's, where the end anchor also
  matches before a final newline and a lookahead refuses one, and a JSON
  Schema validator's, where the end anchor is the end of the string and the
  lookahead adds nothing. So an authoring tool and admission agree on such
  a key and such a code.

The code half is the module attributes `@key_shape` in
`lib/riddler/screens/document.ex` and `@code_shape` in
`lib/riddler/screens/checks.ex`, in the request that carries this entry,
cited by anchor alone; `corpus/screens/admit.json` carries a case for each,
named "A key ending in a newline is refused" and "A check's code ending in a
newline is refused".

### Why an amendment and not a note

`docs/adr/README.md` names a new refusal as sufficient for an Amendment, and
this entry adds one: a key or a code ending in a newline was admitted by
riddler 0.9.0 with no finding, and this entry refuses it.

### What is unchanged

Every key and every code that does not end in a newline is admitted or
refused as before. The finding codes are the ones the record and the
amendment above already name, `document.invalid_key` and
`document.invalid_check`; no code is added. An option's `value` keeps its
own anchored pattern. The transport schema, `priv/schemas/screen-document.schema.json`,
types no key or code pattern and is unchanged.

### What this does not decide

- Whether other patterns in the package that end at the same anchor (a
  button's response path, the `email` and `phone` formats of response
  validation) refuse a trailing newline; each is a later record's.

---

## Amendment, 2026-12-01: `group` and `row`, containers that survive resolution

Status: accepted (2026-12-02, riddler 0.10.0)

Recorded 2026-12-01, bead rd-pnvr. That the layout vocabulary is two
container types, `group` and `row`, beside the `divider` already admitted,
that a card is a style of `group` and not a type, and that there is no
column, tabs, modal or grid type, was ruled by the operator, 2026-11-24.
That `align`, `justify` and `weight` take the words the A2UI protocol uses,
as closed sets a renderer may ignore, and that no spacing and no breakpoint
enters a document, was ruled by the operator, 2026-11-24. The three admit
constraints (no `row` in a `row`, three containers deep at most, `weight`
only on a child of a row), the members of the two closed sets, and that a
group's `style` is an open hint were settled 2026-11-30. The rest - what
counts toward the depth, how each constraint reads through a `variant`,
the finding each refusal raises, and what admission and resolution do with
a container - is this entry's own, written 2026-12-01 at `proposed`.

Every cite below of the package as it stands is read at `5b74d3a`. The code
half is a separate request; nothing below is citable from `lib/`, `priv/` or
`corpus/` until it lands, so what it adds is described here, not cited.
ADR-0005 carries the companion amendment of the same date, headed "a
presented screen's elements are a tree", for what of this crosses the wire.

### What the record now decides

**The registry gains `group` and `row`, and only those.** At `5b74d3a` the
registry knows `boolean_question`, `button`, `choice_question`, `divider`,
`heading`, `image`, `link`, `secret_question`, `text`, `text_question` and
`variant` (the module attribute `@types` in
`lib/riddler/screens/registry.ex`). The code half adds `group` and `row` to
it and nothing else. A document naming `column`, `tabs`, `modal`, `grid`,
`list`, `card` or any other type the registry does not know is refused
`document.unknown_type`, as an unknown type is today (the private
`node_findings/3` in `lib/riddler/screens/document.ex`).

**A `group` is a titled, vertical run of elements.** It carries:

| Field | Required | What it is |
|---|---|---|
| `elements` | yes | its children, a list of elements, in the order the visitor is shown them |
| `title` | no | a template in the ADR-0003 subset, rendered as `text` and `label` are |
| `style` | no | an open hint: a string, `plain` and `card` named, any other string passed through |

A group's children are shown one after another, as a screen's are. Its
`title` names what the children have in common; a renderer that draws a
titled group draws the title with it. `style` is a hint in the sense of the
amendment above headed "`image`, `divider` and `link`, the URL rule, the
date and time formats, the hints and an accessible label": `card` asks for
the group to be drawn as a card and `plain` for no frame, and a renderer may
ignore either. A `style` that is there and is not a string is
`document.invalid_style`, as on every element whose type names one. Absent,
the renderer chooses.

**A `row` is its elements side by side, where there is room.** It carries:

| Field | Required | Members | Absent |
|---|---|---|---|
| `elements` | yes | its children, a list of elements, in the order the visitor is shown them | - |
| `align` | no | `start`, `center`, `end`, `stretch` | the renderer's |
| `justify` | no | `start`, `center`, `end`, `space_between` | the renderer's |

`align` places the children across the row and `justify` along it. Both
sets are closed and checked at admit: a value that is there and is not one
of its set's members, a string or not, is `document.invalid_hint`, its
`field` the hint's name. The members are written in snake case, so the
protocol's `spaceBetween` is `space_between`; its `spaceAround`,
`spaceEvenly` and a `stretch` for `justify` are not members. A renderer may
ignore either hint. A row adds no meaning a visitor reads: where there is
no room for its children side by side, a renderer stacks them in the order
written.

**`weight` is on a child of a row and nowhere else.** An element that is a
row's child may carry `weight`, a number above zero, integer or not, which
asks for that child's share of the row's length against its siblings'.
A renderer may ignore it. A `weight` that is there and is not a number
above zero is `document.invalid_hint`, its `field` `"weight"`. A `weight`
on any element that is not a row's child is `document.weight_outside_row`,
its `field` `"weight"` and its `element_key` the element carrying it, and
is not also checked for its value. That holds in a version 2 document. In
a document read as version 1, which cannot carry a row, `weight` is a field
that version does not know, dropped at admit with no finding as it is
today, so no version 1 document gains a finding for it. What counts as a
row's child is said below, through a `variant`.

**What a document does not carry.** No field for spacing, padding, a
color, a breakpoint or an order enters a group, a row or any element. Structure is the document's; appearance is the renderer's. Such a
field on a group or a row is a field its type does not name, dropped at
admit with no finding, as any such field is today (the moduledoc of
`Riddler.Screens.Document` in `lib/riddler/screens/document.ex`: "A field
this version does not know is not carried onto the admitted element"). The
order the
visitor is shown and reads elements in is the order the document writes
them, in every layout.

**Three admit constraints, each refused by name.** Each is a finding of
`validate/1`, on the element that breaks it:

| Constraint | Code | `field` | `element_key` |
|---|---|---|---|
| A `row` is not a row's child. | `document.row_in_row`, new | `"type"` | the inner row's |
| A `group` or `row` sits inside at most two other groups and rows. | `document.container_too_deep`, new | `"type"` | the container too deep |
| `weight` is on a row's child only. | `document.weight_outside_row`, new | `"weight"` | the element carrying it |

The depth of a `group` or a `row` is the number of groups and rows it sits
inside, plus one: a group or row on a screen's own list has depth 1. A
`variant` counts for nothing, because it is replaced by one of its
candidates and is never part of a presented screen. Depth 3 is admitted,
so a screen holding a group holding a row holding a group is the deepest
arrangement, and a container at depth 4 is `document.container_too_deep`.
One finding is raised for the shallowest container past the cap on each
path, and the containers inside it are not reported again.

A row's child is an element on the row's own `elements` list that is not a
`variant`, or a candidate of a `variant` that is itself a row's child by
this rule, through any number of variants. That is the element a presented
row holds in the variant's place once the variant has resolved. So a `row`
that is the candidate of a variant on a row's list is `document.row_in_row`,
and a `weight` on such a candidate is admitted. A `weight` on the `variant`
itself is `document.weight_outside_row`: a variant is never presented, so
its weight could reach nothing. A row inside a group inside a row is not a
row's child, and is admitted as far as this constraint reads.

**A `group` and a `row` follow every rule an element follows.** Each has a
`type` and a `key` matching `[a-z][a-z0-9_]*`, and each may carry a
`condition` and the `accessible_label` and `accessible_description` any
element may carry. Every key in a document - a screen's, a container's, or
an element's at any depth - is unique across the whole document, as the
Decision's "Every node has a `key`" says: `document.duplicate_key` reads
every element under a group or a row, as it reads every candidate under a
variant today. A container whose `elements` is missing is
`document.missing_field`, its `field` the key the document's version spells,
as a variant's is. A container whose `elements` is an empty list is
admitted, as a screen's empty list is, and resolves to nothing by the rule
below.

**Each version has one spelling, and a version 1 document has no group or
row.** A version 2 document spells a group's and a row's children
`elements`, as it spells a screen's and a variant's; the refusal of the
other version's key, `document.other_version_spelling`, reaches a group and
a row as it reaches a variant. `group` and `row` are types of version 2
only. In a document read as version 1, which a document declaring no
version is, an element whose `type` is `group` or `row` is
`document.unknown_type`, its message naming the types version 1 knows, and
what it carries is carried nowhere, as for any type the registry does not
know. So a version 1 document cannot spell a container that survives
resolution, every version 1 document admitted at `5b74d3a` is admitted
unchanged, and the upgrade task's two changes stay the whole of what it
does.

**A container's `condition` hides its whole subtree.** A group or a row
whose condition is false is absent, with everything under it, silently. One
whose condition cannot be decided is absent and reported in
`undecidable_conditions` under its own key, as any element is (the `Riddler.Screens`
moduledoc, "What resolution does to an element"), and no condition under it
is evaluated or reported. A hidden container's templates, its `title` and
everything under it, are never rendered and contribute no missing variable.
A child's own condition hides that child, and only it.

**A group or a row survives resolution; a variant still does not.** A
shown group or row is in the resolved screen where the document wrote it,
carrying `type`, `key`, the hints it was written with, its `title` rendered
where it has one, and `elements`: its shown children, each resolved by
every rule of this record, in order. It carries no `condition`. A
`variant` resolves to its winner exactly as today, wherever it sits, so a
variant on a row's list puts its winner on that row's list, and a variant
whose candidate is a group puts that whole group in its place when the
candidate wins. A resolved screen is therefore a tree whose only interior
elements are groups and rows. The Decision's "A resolved screen is the same
shape as the screen it came from" holds, with its "Variants are collapsed to
their winner" said of variants alone.

**A container left with no shown child is absent.** After its children
are resolved, a group or a row none of which is shown - each hidden, each a
variant no candidate won, each a container itself absent, or none written -
is absent from the resolved screen, as a variant no candidate won is. That
is not reported: no condition went undecided by it. Its `title` is not
rendered and contributes no missing variable. A container is never
presented empty.

**The responses, the buttons and validation read the tree.** A question
inside a group or a row is the same question: its response is
`responses.<key>`, a condition and a template read it by that path, and
moving a question into or out of a container changes no response, no
condition and no template. `Riddler.Screens.validate_screen/3,4` validates
every question shown anywhere in the resolved tree, and a pressed button's
`validates` is read wherever the button sits. `document.duplicate_outcome`
compares the buttons a screen can show together, and a group's or a row's
children are shown together: two buttons under one group or one row, or
under any two containers on a screen, are compared, and only two buttons in
different arms of one `variant` are exempt, as today (the moduledoc of
`Riddler.Screens.Document` at `5b74d3a`, its `document.duplicate_outcome`
bullet).

### Typespecs

A contract for the code half, as the record's own typespecs are. The
`element` type of the amendment above of 2026-11-24 headed "the children of
a screen are `elements`, as `schema_version` 2" stands; these are the two
types' shapes within it.

```elixir
@type group :: %{
        :type => String.t(),
        :key => String.t(),
        :elements => [element()],
        optional(:condition) => String.t(),
        optional(:title) => String.t(),
        optional(:style) => String.t(),
        optional(atom()) => term()
      }

@type row :: %{
        :type => String.t(),
        :key => String.t(),
        :elements => [element()],
        optional(:condition) => String.t(),
        optional(:align) => String.t(),
        optional(:justify) => String.t(),
        optional(atom()) => term()
      }

# On an element that is a row's child, by the rule above.
@type weight :: number()
```

### Worked examples

These are from patron registration, a visitor becoming a library patron,
the example world the repository names for new teaching text.

A version 2 screen with a titled card group holding a row of two questions,
and a variant whose candidates are a group and a text:

```json
{
  "schema_version": 2,
  "id": "patron_registration",
  "screens": [
    {
      "key": "patron_name",
      "title": "Your name",
      "elements": [
        {
          "type": "group",
          "key": "name_card",
          "title": "Name on your card, {{ context.first_name }}",
          "style": "card",
          "elements": [
            {
              "type": "row",
              "key": "name_row",
              "align": "start",
              "justify": "space_between",
              "elements": [
                {
                  "type": "text_question",
                  "key": "given_name",
                  "label": "Given name",
                  "required": true,
                  "weight": 1
                },
                {
                  "type": "text_question",
                  "key": "family_name",
                  "label": "Family name",
                  "required": true,
                  "weight": 2
                }
              ]
            }
          ]
        },
        {
          "type": "variant",
          "key": "guardian_notice",
          "elements": [
            {
              "type": "group",
              "key": "guardian_group",
              "condition": "context.age < 13",
              "title": "A parent or guardian",
              "elements": [
                {
                  "type": "text_question",
                  "key": "guardian_name",
                  "label": "Their name",
                  "required": true
                }
              ]
            },
            {
              "type": "text",
              "key": "adult_notice",
              "text": "Your card is ready the same day."
            }
          ]
        },
        {
          "type": "button",
          "key": "name_next",
          "label": "Continue",
          "outcome": "name_submitted"
        }
      ]
    }
  ]
}
```

Resolved with `resolve_screen(document, "patron_name", root)`, where the
root's `"context"` is `{"first_name": "Ada", "age": 34}`, it answers this
screen, in its data form:

```json
{
  "key": "patron_name",
  "title": "Your name",
  "elements": [
    {
      "type": "group",
      "key": "name_card",
      "title": "Name on your card, Ada",
      "style": "card",
      "elements": [
        {
          "type": "row",
          "key": "name_row",
          "align": "start",
          "justify": "space_between",
          "elements": [
            {"type": "text_question", "key": "given_name", "label": "Given name", "required": true, "weight": 1},
            {"type": "text_question", "key": "family_name", "label": "Family name", "required": true, "weight": 2}
          ]
        }
      ]
    },
    {"type": "text", "key": "adult_notice", "text": "Your card is ready the same day."},
    {"type": "button", "key": "name_next", "label": "Continue", "outcome": "name_submitted"}
  ]
}
```

The group and the row are where the document wrote them; the variant is
replaced by its winner, the guardian group's condition being false. With
`"age": 9` the guardian group wins and sits in the variant's place, titled
and holding its one question. With a root carrying no `"age"`, the guardian
group's condition is undecidable: it is hidden and reported under
`guardian_group` in `undecidable_conditions`, and the text wins.

Things an author might write, and what `validate/1` says of each:

- `name_row` with a second `row` among its `elements`:
  `document.row_in_row`, its `field` `"type"` and its `element_key` the
  inner row's.
- `name_row` with a `variant` among its `elements` whose candidate is a
  `row`: `document.row_in_row` on that candidate.
- `given_name` replaced by a `group` holding a `row`: the group is at
  depth 3 and admitted, and the row inside it is at depth 4,
  `document.container_too_deep`, its `element_key` that row's. It is not a
  row's child, so it is not also `document.row_in_row`.
- `weight` on `adult_notice`, which is a variant's candidate on the screen's
  list and not a row's child: `document.weight_outside_row`, its `field`
  `"weight"`.
- `weight` on the `guardian_notice` variant, were it on `name_row`'s list:
  `document.weight_outside_row`; on a candidate of that variant, admitted.
- `"weight": 0` or `"weight": "1"` on `given_name`: `document.invalid_hint`,
  its `field` `"weight"`.
- `"justify": "space_around"` or `"align": "middle"` on `name_row`:
  `document.invalid_hint`, its `field` the hint's name.
- `"style": 2` on `name_card`: `document.invalid_style`. `"style":
  "outlined"` is admitted and passed through.
- `"gap": 8` or `"breakpoint": "small"` on `name_row`: nothing; the field
  is dropped at admit.
- `"type": "column"`: `document.unknown_type`.
- `name_card` with no `elements`: `document.missing_field`, its `field`
  `"elements"`.
- The same screen in a version 1 document, its children spelled `nodes`:
  `document.unknown_type` on `name_card` and on `guardian_group`, and
  nothing under either is read.
- A second button under `name_card` raising `name_submitted`:
  `document.duplicate_outcome` on whichever of the two buttons comes second
  in document order.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". The Decision answers a `group` or a `row` with
`document.unknown_type`, and collapses every container to its winner; this
entry admits both types and keeps them in the resolved screen. It also adds
refusals, the mark the README names as sufficient.

### What is unchanged

A document that carries no `group` and no `row` is admitted, validated and
resolved as at `5b74d3a`, finding for finding, and its resolved screen is a
flat list as before, with one exception: a version 2 document that carries
`weight` on an element that is not a row's child, which `validate/1`
admitted at `5b74d3a` with the field dropped, is now refused
`document.weight_outside_row`. A version 1 document answers as before,
`weight` or not. A `variant`, its candidates, its first-match rule and
its two refusals are unchanged. Every other element type, field, finding
code and refusal stands; `document.invalid_hint`,
`document.invalid_style`, `document.missing_field`,
`document.unknown_type`, `document.duplicate_key` and
`document.duplicate_outcome` keep their codes and read more elements. The
runtime dependencies stay `predicator` and `solid`. The vocabulary is the
record's: `responses`, `context`, `outcome`, `writes`, `elements`,
`element_key`, and a question owns its `answer_options`.

### What this does not decide

- What a client that does not know `group` or `row` is handed, and how a
  client says which types it knows; a later entry decides that.
- A third container type, a third member of `align` or `justify`, or a
  `style` value this package checks.
- How a renderer draws a group, a row or a weight, where it stacks a row,
  and the spacing between elements, all of which stay the renderer's.

---

## Amendment, 2026-12-01: a host's own kinds, in a set the host writes and passes

Status: proposed

Recorded 2026-12-01, bead rd-kw4i. ADR-0005 carries the companion amendment
of the same date, headed "named type sets, the sets a client supports, and
the answer fitted to them", which names the sets and decides what a present
answers for a client's. That riddler 0.9.0 keeps a host's own element type
`document.unknown_type`, and that a host's own types are admitted in a later
release with the named type sets, was ruled by the operator, 2026-11-25.
That a host registers its kinds with "a set module the host writes (name,
types, a schema fragment per type), passed as an option wherever it admits,
resolves, validates or presents; never app config, never a global
registry" was ruled by the operator, 2026-11-30. The rest - the
behaviour's name and callbacks, the option's spelling, what a host's kind
may be, and what a call answers for a set it cannot read - is this entry's
own, written 2026-12-01 at `proposed`.

Every cite below of the package as it stands is read at `8ccc751`. The code
half is a separate request; nothing below is citable from `lib/`, `priv/` or
`corpus/` until it lands, so what it adds is described here, not cited.

### What the record now decides

**A host's kind is a type module, in a set module the host writes.** A kind
is a module implementing `Riddler.Screens.Type`, `fields/0` and
`validate/1`, as each of the registry's types does (the behaviour in
`lib/riddler/screens/type.ex` at `8ccc751`). The host puts its kinds in a
set: a module implementing a new behaviour, `Riddler.Screens.TypeSet`, of
three callbacks.

| Callback | What the set answers |
|---|---|
| `name/0` | its name, `<host>.<name>/<n>`, its owner not `riddler`, as ADR-0005's companion amendment of this date decides |
| `types/0` | its kinds: a map from the type name a document spells, matching `[a-z][a-z0-9_]*`, to the kind's module |
| `schema/1` | for one of its type names, the JSON Schema fragment describing an element of that kind |

The fragment describes an element of the kind wherever the package writes a
schema that names a set's types. Admission, validation, resolution and
presenting read the kind's module, never its fragment.

**A set is passed in the call, and only there.** A host passes its sets to
each call that admits, validates, resolves or presents one of its
documents. `Riddler.Screens.Document.admit/1` and
`Riddler.Screens.Document.validate/1` each gain a last argument, a keyword
list whose `:sets` is a list of set modules, and its absence answers
exactly as each answers without this entry, the amendment above of this
date headed "`group` and `row`, containers that survive resolution"
included; a function the code half finds reading
an element's type for resolution or for a screen's responses takes the sets
the same way. `Riddler.Journey.present/3` takes them under `"sets"` in a
screen status's options, as ADR-0005's companion amendment decides. At
`8ccc751` the registry is read by admission and validation (the aliased
`Registry` in `lib/riddler/screens/document.ex`, `Registry.fetch/2` with
the document's version), by the upgrade (`Registry.fetch(type, 1)` in
`lib/riddler/screens/upgrade.ex`) and by the authoring schema
(`lib/riddler/screens/authoring.ex`), and the same option reaches each
public function that reads an element's type. The package knows a host's
kind in a call because that call was passed its set, and in no other: it
reads no application configuration, no process and no persistent or global
table for one, and at `8ccc751` nothing under `lib/` reads any of them.

**A type in no passed set is refused as without this entry.** An element
whose type is neither one the registry knows for the document's version nor
a type of a passed set is `document.unknown_type` (the private
`node_findings/4` in `lib/riddler/screens/document.ex` at `8ccc751`), and
what it carries is carried nowhere, as for any type the registry does not
know. Its message names the types the registry knows for the document's
version, `Registry.types(version)` at `8ccc751`, and the passed sets'
types. A document validated with no set passed is answered as the package
answers it without this entry, the amendment above of this date headed
"`group` and `row`, containers that survive resolution" included, finding
for finding.

**The core registry stays closed.** The registry's `@types`
(`lib/riddler/screens/registry.ex` at `8ccc751`) holds `group` and `row` by
the amendment above of this date and nothing by this one. No function adds
a type to it, and a host's kind never enters it.

**What a host's kind is.** A kind is an element type of version 1 and of
version 2 alike, admitted with the fields its module's `fields/0` names, as
every type is. Everything an element needs that is not particular to its
type - the key, the condition, the templates, the duplicate check - is done
for a kind as for any element, as the moduledoc of `Riddler.Screens.Type`
at `8ccc751` says of every type: a field of a kind named as one of the
package's template fields is a template. A kind is a leaf: it holds no
`elements` and is never transparent, so a client whose sets do not hold it
is refused the screen and never handed its children. It is not a question
and not a button: it asks the visitor nothing, and it raises no outcome,
`"moves"` listing the outcomes of shown `button` elements (the private
`outcomes/1` in `lib/riddler/journey.ex` at `8ccc751`). Presented, a shown
kind's element carries its admitted fields in data form, its templates
rendered, as any element does.

**A set the call cannot read is an argument error.** A passed set whose name
is not of the shape, whose owner is `riddler`, which names a type the
registry knows, or which shares its name or a type name with another set
passed to the same call, makes the call raise `ArgumentError` naming the
set. A set module is the host's code, passed beside its data, as a root
that is not a map is refused by a guard at `8ccc751` (`present/3` in
`lib/riddler/journey.ex`); no document, context or response a visitor can
produce raises.

### Typespecs

A contract for the code half, as the record's own typespecs are.

```elixir
defmodule Riddler.Screens.TypeSet do
  @callback name() :: String.t()
  @callback types() :: %{String.t() => module()}
  @callback schema(type :: String.t()) :: map()
end

# Riddler.Screens.Document; opts: optionally sets: [module()]
@spec admit(term(), keyword()) :: t() | nil
@spec validate(t(), keyword()) :: {:ok, t()} | {:error, [Finding.t()]}
```

### Worked examples

These are from patron registration, the example world the repository names
for new teaching text. The library shows a new patron a preview of the card
it is about to print, a kind of its own:

```elixir
defmodule Library.Kinds do
  @behaviour Riddler.Screens.TypeSet

  @impl true
  def name, do: "library.kinds/1"

  @impl true
  def types, do: %{"card_preview" => Library.Kinds.CardPreview}

  @impl true
  def schema("card_preview") do
    %{
      "type" => "object",
      "required" => ["type", "key", "label"],
      "properties" => %{
        "type" => %{"const" => "card_preview"},
        "key" => %{"type" => "string"},
        "label" => %{"type" => "string"}
      }
    }
  end
end

defmodule Library.Kinds.CardPreview do
  @behaviour Riddler.Screens.Type

  @impl true
  def fields, do: %{required: [:label], optional: []}

  @impl true
  def validate(_element), do: []
end
```

A version 2 document with a screen showing one:

```json
{
  "schema_version": 2,
  "id": "patron_registration",
  "screens": [
    {
      "key": "card_ready",
      "title": "Your card is ready",
      "elements": [
        {
          "type": "card_preview",
          "key": "new_card",
          "label": "Library card for {{ context.first_name }}"
        },
        {
          "type": "button",
          "key": "card_done",
          "label": "Finish",
          "outcome": "card_seen"
        }
      ]
    }
  ]
}
```

- Admitted and validated with `sets: [Library.Kinds]`: `{:ok, document}`,
  `new_card` carrying its `label`. Resolved for a root whose `"context"` is
  `{"first_name": "Ada"}`, `new_card` is `{"type": "card_preview", "key":
  "new_card", "label": "Library card for Ada"}`.
- Admitted and validated with no set: `document.unknown_type` on
  `new_card`, as riddler 0.9.0 answers.
- With `sets: [Library.Kinds, Library.MoreKinds]`, where the second also
  names `card_preview`, or with a set whose `name/0` is
  `"riddler.kinds/1"`: `ArgumentError`, naming the set.
- Presented with `"sets" => [Library.Kinds]`, the screen is handed as is to
  a client naming `library.kinds/1` beside a core set, and refused with
  `unsupported_elements` to one that does not, by ADR-0005's companion
  amendment.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". At `8ccc751` an element whose type the registry does not know is
`document.unknown_type` in every call; from this entry, a call passed a set
holding that type admits it. Two functions gain an argument and the
package gains a behaviour.

### What is unchanged

A call passed no set admits, validates, resolves and presents as the
package does without this entry, the amendment above of this date headed
"`group` and `row`, containers that survive resolution" included. The
registry's types are the ones the amendment above of this
date gives it. Every element type, field, finding code and refusal stands;
`document.unknown_type` keeps its code. A host's kind is never admitted by
application configuration, a process or a global table. The runtime
dependencies stay `predicator` and `solid`. The vocabulary is the record's:
`responses`, `context`, `outcome`, `writes`, `elements`, `element_key`, and
a question owns its `answer_options`.

### What this does not decide

- Whether a host's kind may hold elements, collect a response or raise an
  outcome; in this entry it does none of these.
- The first host's own kinds and documents.
- What the authoring schema and its instructions write for a set's kinds,
  beyond reading each kind's fragment.

---

Noted 2026-12-02. The amendments above headed "a key or a check's code that
ends in a newline is not in its shape" and "`group` and `row`, containers
that survive resolution" move from `proposed` to `accepted`, each Status line
flipped in place and nothing else in them reworded. The record's own Status
stays accepted, and its row in `docs/adr/README.md` is unchanged. The flip
was decided by the conductor under a standing consent, 2026-12-02. Each
shipped in riddler 0.10.0, the commit tagged `v0.10.0` (`e3a656a`) and
published on Hex, and each was re-verified at that commit, every cite
re-located by anchor and every worked example run.

**A key or a check's code that ends in a newline is not in its shape.** Its
code half is `5b74d3a`: the module attributes `@key_shape` in
`lib/riddler/screens/document.ex` and `@code_shape` in
`lib/riddler/screens/checks.ex`, each ending in a lookahead that refuses a
final newline. What was read:

- `corpus/screens/admit.json` holds the two cases the amendment names, by
  their names.
- Every authoring schema the package ships writes those two sources as the
  `pattern` of a key and of a check's `code`, through `key_pattern/0` and
  `code_pattern/0`: the schema at the top of `priv/authoring/`, and from
  `33a63b8` the schema for each of `riddler.screens/1` and
  `riddler.screens/2` beside it.
- `priv/schemas/screen-document.schema.json` types no key or code pattern.
  It changed after this amendment for the amendment of this date headed
  "`group` and `row`, containers that survive resolution" (`ddc8c4e`: a
  description, and an untyped `weight`), and not for this one; "is
  unchanged" is read as unchanged by this amendment.

**`group` and `row`, containers that survive resolution.** Its code half is
`ddc8c4e` (the two types, the closed sets, the admit constraints, resolution
and the schemas); `7050be6`, `7199e37`, `4701bf4` and `8ccc751` (`weight`
carried on a row's child alone, and what `upgrade/1` leaves refused); and
`98a2830` (response validation, a pressed button's `validates`, the outcomes
and `document.duplicate_outcome` read at every depth). What was read:

- The worked screen is admitted, and `resolve_screen/3` answers it as written
  for the root with `"age": 34`. With `"age": 9` the guardian group sits in
  the variant's place; with no `"age"` the text wins and `guardian_group` is
  in `undecidable_conditions`.
- Every thing an author might write answers the finding listed, its `field`
  and its `element_key`, the version 1 form answering `document.unknown_type`
  on `name_card` and `guardian_group` and nothing under either.
- A row inside a group inside a row is admitted; a chain of five containers
  raises one `document.container_too_deep`, on the container at depth 4; a
  group carrying `nodes` in a version 2 document is
  `document.other_version_spelling`; a key repeated across two containers is
  `document.duplicate_key`; a `weight` of `0` off a row's child is
  `document.weight_outside_row` alone; a `weight` in a version 1 document is
  dropped with no finding; a version 1 `group` is `document.unknown_type`, its
  message naming the types version 1 knows.
- An empty group is admitted and absent once resolved; a container whose
  condition is undecidable is absent and reported under its own key; neither
  a hidden container's templates nor an emptied container's title adds a
  missing variable.
- A question under a row is validated by `validate_screen/3`, and a button
  under a group under a row is the pressed button `validate_screen/4` reads.
- `@types` in `lib/riddler/screens/registry.ex` holds the eleven types and
  `group` and `row`, the two read at version 2 only.

These sentences are read, not changed:

- **The upgrade.** The group-and-row amendment says "the upgrade task's two
  changes stay the whole of what it does". `upgrade/1` still makes those two
  changes and no other. From `4701bf4` and `8ccc751` its doc names the version
  1 documents it leaves refused by another finding once upgraded, one
  carrying a `weight` and one carrying a `group` or a `row`; that is this
  amendment's rules read on the upgraded document, not a third change.
- **A later entry.** The group-and-row amendment leaves to a later entry what
  a client that does not know `group` or `row` is handed. ADR-0005's amendment
  of 2026-12-01 headed "named type sets, the sets a client supports, and the
  answer fitted to them", accepted the same day, is that entry.
- **Their own status.** Each amendment's opening paragraph calls its own part
  written "at `proposed`". It was written so; it now reads accepted, by this
  note.
- **What is described and not cited.** The group-and-row amendment says
  nothing it adds is citable from `lib/`, `priv/` or `corpus/` until the code
  lands, and the newline amendment cites its code half by anchor alone. All
  of it has landed, at the commits above.

---

## Amendment, 2026-12-03: the public functions that take a host's sets

Status: proposed

Recorded 2026-12-03, bead rd-kyer. The amendment above headed "a host's own
kinds, in a set the host writes and passes" says that "the same option
reaches each public function that reads an element's type", and that "a
function the code half finds reading an element's type for resolution or
for a screen's responses takes the sets the same way". At riddler 0.10.0
five public functions that read an element's type take no set. That the
record names the functions that take the sets, and that the code as
shipped stays, was ruled by the operator, 2026-12-03. The rest - which
functions, and what each that takes no set answers for a host's kind - is
this entry's own, written 2026-12-03 at `proposed`.

Every cite below is read at the commit tagged `v0.10.0` (`e3a656a`), and
each answer below was run there. This entry has no code half.

### What the record now decides

**These take a host's sets, and only these.**

| Public function | Where it takes the sets |
|---|---|
| `Riddler.Screens.Document.admit/2` | `:sets` in its keyword options |
| `Riddler.Screens.Document.validate/2` | `:sets` in its keyword options |
| `Riddler.Screens.resolve/3` | `:sets` in its keyword options |
| `Riddler.Screens.resolve_screen/4` | `:sets` in its keyword options |
| `Riddler.Journey.present/3` | `"sets"` in a screen status's options |
| `mix riddler.authoring` | `--set`, once per set, with `--into` |

The first five are the calls the moduledoc of `Riddler.Screens.TypeSet`
lists (`lib/riddler/screens/type_set.ex`); the task's `--set` is in
`lib/mix/tasks/riddler.authoring.ex`. Each refuses a set it cannot read
with `ArgumentError`, as the amendment above decides.

**These read an element's type and take no set.** The first four each
answer a document carrying a host's kind as they answer one without,
because a kind is a leaf that asks the visitor nothing and raises no
outcome, as the amendment above decides; none of the four needs the set to
answer it. The fifth, `fit/2`, reads an answer rather than a document, and
refuses one that holds a host's kind.

- `Riddler.Screens.upgrade/1`. It admits the raw document with
  `Riddler.Screens.Document.admit/1`, passed no set, only to read its
  version, and a host's kind there is `document.unknown_type` without
  changing the version read. It then reads the registry to ask whether a
  version 1 type is a container (the private `container?/1` in
  `lib/riddler/screens/upgrade.ex`). A host's kind is not in the registry,
  so it reads as no container and is carried into the version 2 document
  with its fields as written. The upgraded document is admitted with the
  host's sets as any version 2 document is.
- `Riddler.Screens.validate_screen/3` and `validate_screen/4`. Each takes a
  document already admitted, and a kind it carries was admitted with its
  set. Resolving the screen and validating its responses read a kind as a
  leaf with no response, so a screen holding one answers `:ok` where its
  questions are answered and their findings where they are not, as it
  would without the kind.
- `Riddler.Screens.seal_secrets/4`. It reads a screen's secret questions
  and nothing else.
- `Riddler.Journey.fit/2`. It reads `"supports"` alone, over the package's
  own sets, as its doc says: a name that is not one of the package's sets
  holds no type there. So a screen answer holding a host's kind is refused
  with `unsupported_elements` whatever sets the client names, that host's
  set included. A host's set is fitted by `present/3`, or by a host's
  `present/2` that calls it.

### Which sentences this supersedes

- "the same option reaches each public function that reads an element's
  type", in the amendment above: the option reaches the six above.
- "a function the code half finds reading an element's type for resolution
  or for a screen's responses takes the sets the same way", in the same
  paragraph: `resolve/3` and `resolve_screen/4` take them;
  `validate_screen/3` and `validate_screen/4`, which read a screen's
  responses, do not.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the
rule stated above answers a call one way, and this entry answers the same
call another". The amendment above answers which public functions take a
host's sets with every one that reads an element's type; this entry answers
it with six, and names five that read a type and take none.

### What is unchanged

Nothing under `lib/`, `priv/` or `corpus/` changes, and every answer
riddler 0.10.0 gives stands. A host's kind is still known in a call only
because that call was passed its set. A type in no passed set is still
`document.unknown_type`, the core registry stays closed, and a set the call
cannot read still raises `ArgumentError`. The vocabulary is the record's:
`responses`, `context`, `outcome`, `writes`, `elements`, `element_key`, and
a question owns its `answer_options`.

### What this does not decide

- Whether a later release gives `upgrade/1`, `validate_screen/3`,
  `validate_screen/4` or `seal_secrets/4` a host's sets; while a kind is a
  leaf that asks nothing, none of their answers would change.
