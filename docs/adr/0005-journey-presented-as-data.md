# ADR-0005: A Journey is presented as data - a screen, waiting or done - and a host's context is replaced whole

Status: accepted (2026-10-20, riddler 0.4.0)

Recorded 2026-10-20, bead rd-4jb. The status a host passes as data and the
string-keyed answer `present/3` gives were ruled by the operator,
2026-10-19. The context replaced whole, with the responses untouched, was
ruled by the operator, 2026-10-19. The third argument of `present/3` being
the root every `Riddler.Screens` function takes was ruled by the operator,
2026-10-20. The `{:ok, answer}` wrapping, the two refusals' spellings and
the corpus capability ids were ruled by the operator, 2026-10-20. Where a
screen's diagnostics sit in the answer and the name `put_context/2` were
decided by the conductor under a standing consent, 2026-10-20.

This record is written before any code it describes. Every cite of `lib/`
below was read at `01c2261`.

## Context

**A Journey is one visitor's execution through a set of screens.** The
execution belongs to a workflow engine on the host's side: it waits for the
visitor, waits for a back office, and moves from one screen to the next
over minutes or days. What this package already does is the content half
of each step. `Riddler.Screens.resolve_screen/3` (`lib/riddler/screens.ex`
at `01c2261`) answers one named screen of an admitted document against a
root, with the diagnostics its resolution produced, or
`{:error, :no_such_screen}` when the document declares no screen under that
key. ADR-0002's amendment "the screen validated is the screen shown", under
"A single-screen call returns its diagnostics", is why the diagnostics come
back beside the screen.

**What is missing is the step's answer as a whole.** At any moment a host's
execution is in one of three places for the visitor: showing a screen,
waiting on something that is not the visitor, or finished. Without an
envelope stated here, a host that carries a Journey to a client invents its
own for those three, and two hosts invent two. A client that renders a
Journey - a browser page, a native app - then has to know which host it is
talking to. The three places are few and fixed, and a screen is already
this package's to resolve, so the envelope is this package's to state.

**What a Journey carries between steps.** The root every `Riddler.Screens`
function reads has two halves (`Riddler.Screens` moduledoc, "The root", at
`01c2261`): `"context"`, what the host knows, and `"responses"`, what the
visitor has submitted so far. Over a Journey the host's half changes: a
library card number is issued, a returning visitor is recognized, a flag is
withdrawn. The host sends its context complete at each step, so the
question is what happens to the context the root already held.

**What must not move.** ADR-0001 leaves transport, authentication,
streaming, the identity and durability of a visitor's execution, and the
editor open ("Nothing here decides transport, ..." in its Consequences),
and ADR-0002's Consequences leave them open in the same words. The
explanation page "What Riddler is for", under "What it leaves to the host",
says storage and what happens next are the host's, and that Riddler never
calls back into a workflow engine. This record keeps every one of those
where it is.

## Decision

### 1. A new module, `Riddler.Journey`, of pure functions

`Riddler.Journey` is a module of this one package, beside `Riddler.Screens`
and `Riddler.Template`. It holds two functions, `present/3` and
`put_context/2`. Both are pure: they consult no store, start no process,
keep no state between calls, and read no execution. There is no behaviour
for a host to implement and no callback this package calls; a host calls
these functions and uses what they give back.

### 2. The host passes its status as data

The host decides where its execution is and says so with one of three
values:

- `{:screen, key}` - the visitor is to be shown the screen the document
  declares under `key`;
- `:waiting` - the execution is waiting on something that is not the
  visitor;
- `:done` - the execution has finished.

Mapping its execution onto one of the three is the host's. Riddler never
reads an execution to find out.

### 3. `present/3` answers a string-keyed map

`Riddler.Journey.present(document, status, root)` takes an admitted
document, the status and the root, in the order `resolve_screen/3` takes
the document, a screen key and the root. The root is the same map every
`Riddler.Screens` function takes, read for `"context"` and `"responses"`
and nothing else; an absent half is an empty map, as it is there.

| Status | Answer |
|---|---|
| `{:screen, key}`, a key the document declares | `{:ok, %{"state" => "screen", "screen" => screen}}` |
| `{:screen, key}`, a key the document does not declare | `{:error, :no_such_screen}` |
| `:waiting` | `{:ok, %{"state" => "waiting"}}` |
| `:done` | `{:ok, %{"state" => "done"}}` |
| anything else | `{:error, :unknown_status}` |

`"state"` is exactly one of `"screen"`, `"waiting"` and `"done"`, and
`"screen"` is a key of the answer exactly when `"state"` is `"screen"`. The
answer for waiting and the answer for done carry nothing else: no reason,
no retry hint, no outcome. For those two the document is not read.

**The answer is wrapped**, ruled by the operator, 2026-10-20. The
package's convention for a function that can fail is
`{:ok, value} | {:error, reason}` (`CLAUDE.md`, "Conventions", the first
bullet), and `present/3` can be handed a key the document does not
declare. `resolve_screen/3` answers that case `{:error, :no_such_screen}`,
and `present/3` answers it with the same tuple rather than a second
spelling of the same mistake. The string-keyed map is the value inside
`{:ok, ...}`.

**A status outside the three is refused**, ruled by the operator,
2026-10-20: `present/3` answers `{:error, :unknown_status}`, an atom beside
`:no_such_screen`, so a host that builds its status from its own data is
told rather than handed an exception.

**The screen is data, and its diagnostics come with it.** `"screen"` holds
what `resolve_screen/3` answers for that key and root, in its data form:
`"key"`, `"title"` and `"nodes"` as resolution leaves them - hidden nodes
absent, each container collapsed to its winner, every template field
rendered, no `condition` anywhere, `writes` carried through - and
`"diagnostics"`, with `"missing_variables"` and `"undecidable_conditions"`
in document order. The encoding rules are the corpus runner's
(`Riddler.Corpus`, "the one encoder", at `01c2261`): structs become maps,
atom keys become strings, and an atom value other than `true`, `false` and
`nil` becomes a string. So an answer can be put on any wire as JSON and
stated byte for byte by a corpus case. A screen carrying its
`"diagnostics"` is new to the `journey.present` cases: the runner's
existing single-screen path for `screens.resolve` encodes the screen alone
and drops the diagnostics (`Riddler.Corpus`, the `{:ok, screen,
_diagnostics}` clause of its `screens.resolve` run, at `01c2261`). The
diagnostics ride inside `"screen"` rather than beside it so that the
answer's own keys are exactly `"state"` and `"screen"`, and so that a
caller is still never handed a screen without the report of resolving it.

`present/3` checks no responses. Whether what the visitor typed is enough
to submit a screen stays `Riddler.Screens.validate_screen/3,4`'s, called by
the host before it moves its execution on.

### 4. `put_context/2` replaces the context whole

`Riddler.Journey.put_context(root, context)` answers `{:ok, root}` with the
root's `"context"` replaced by `context`, whole. Nothing is merged: a key
the previous context held and the new one does not is gone. `"responses"`
and every other key of the root are left exactly as they were. A root with
no `"context"` gets one.

The host sends its context complete on every submit, and a replace is what
makes a key the host withdrew disappear; a merge would keep a withdrawn
flag true for the rest of the Journey.

**A context that is not a map is refused**, ruled by the operator,
2026-10-20: `put_context/2` answers `{:error, :context_not_a_map}`. A
struct is refused the same way: `Riddler.Screens` reads a context that is
not a plain map as an empty one (`submap/2` in `lib/riddler/screens.ex` at
`01c2261`), so putting one would answer a root that every later call reads
as carrying no context at all.

Both functions take a root that is a map, as every `Riddler.Screens`
function does; a root that is not a map is outside their function clauses,
as it is there.

### 5. The corpus capabilities

Ruled by the operator, 2026-10-20: the two functions are held to the
corpus as `journey.present` and `journey.put_context`, one case file each,
`corpus/journey/present.json` and `corpus/journey/put_context.json`. Each
expected answer is in the data form of section 3, and each error is stated
as `{"error": reason}` - `{"error": "no_such_screen"}`,
`{"error": "unknown_status"}`, `{"error": "context_not_a_map"}` - the way
`screens.resolve` already states `no_such_screen`.

### 6. What this package does not own

- **Storage.** Nothing here stores a root, a response, a status or an
  answer. The host keeps them wherever it keeps its executions.
- **The stepper.** Which status comes next - which screen follows a
  submit, when waiting ends, when the execution is done - is the host's
  workflow engine's to decide. `present/3` answers the status it is given.
- **The transport.** How an answer reaches a client, and how a submit
  comes back, is not decided here.
- **Identity.** Which visitor, which execution, and how a client names the
  Journey it is resuming are not decided here.

The transport and identity stay open as ADR-0001 left them, and a commit
that assumes an answer to either is out of scope until a record closes it.
Storage and what happens next stay the host's, as the explanation page
says under "What it leaves to the host".

## Consequences

- A client renders a Journey from one envelope whatever host it talks to:
  it switches on `"state"` and, for a screen, renders `"screen"`.
- A runtime in another language implements the same two functions and is
  held to them by the `journey.present` and `journey.put_context` cases.
- The answer for a screen costs one resolution of one screen, the same work
  `resolve_screen/3` does; waiting and done cost nothing.
- Nothing that exists changes. `Riddler.Screens` and `Riddler.Template`
  keep every answer they give; `Riddler.Journey` is added beside them.
- A host that needs a reason or a retry hint for waiting, or an outcome for
  done, carries it in its own envelope beside the answer; adding one to the
  answer is a new decision for a later record.
- A host that keeps its context in pieces has to assemble it before
  `put_context/2`, because a piece left out is a key removed.

## Typespecs

Minimal, and a contract for the code half rather than a second source of
truth. Elixir's typespecs cannot name a literal string key, so the keys are
in the comments.

```elixir
@typedoc "Where the host's execution is for the visitor."
@type status :: {:screen, screen_key :: term()} | :waiting | :done

@typedoc """
The root every Riddler.Screens function takes: "context" and "responses",
each a string-keyed map. Other keys are carried and never read.
"""
@type root :: map()

@typedoc """
"state" => "screen" | "waiting" | "done", and, only when "state" is
"screen", "screen" => screen().
"""
@type answer :: %{required(String.t()) => String.t() | screen()}

@typedoc """
"key", "title", "nodes" (the resolved nodes, string-keyed) and
"diagnostics" => %{"missing_variables" => [...],
"undecidable_conditions" => [...]}.
"""
@type screen :: %{required(String.t()) => term()}

@spec present(Riddler.Screens.Document.t(), term(), root()) ::
        {:ok, answer()}
        | {:error, :no_such_screen}
        | {:error, :unknown_status}

@spec put_context(root(), term()) ::
        {:ok, root()} | {:error, :context_not_a_map}
```

`present/3`'s status argument and `put_context/2`'s context argument are
typed `term()` because a value outside `status()` and a context that is not
a map are answered with a refusal rather than left outside the function.

## Worked examples

Patron registration: a visitor gets a library card. The document is the
one the README's basic usage admits, one screen, `patron_details`:

```elixir
document =
  Riddler.Screens.Document.admit(%{
    "schema_version" => 1,
    "id" => "patron_registration",
    "screens" => [
      %{"key" => "patron_details", "title" => "Get your library card",
        "nodes" => [
          %{"type" => "text", "key" => "welcome_back",
            "condition" => "context.returning == 'yes'",
            "text" => "Welcome back, {{ context.first_name }}."},
          %{"type" => "text_question", "key" => "reminder_email",
            "label" => "Email for due-date reminders",
            "required" => true, "format" => "email"},
          %{"type" => "button", "key" => "details_next",
            "label" => "Continue", "outcome" => "details_submitted"}
        ]}
    ]
  })
```

**A screen.** The host's execution is at the details screen, for a
returning visitor:

```elixir
root = %{"context" => %{"returning" => "yes", "first_name" => "Ada"}}

Riddler.Journey.present(document, {:screen, "patron_details"}, root)
#=> {:ok,
#    %{
#      "state" => "screen",
#      "screen" => %{
#        "key" => "patron_details",
#        "title" => "Get your library card",
#        "nodes" => [
#          %{"type" => "text", "key" => "welcome_back",
#            "text" => "Welcome back, Ada."},
#          %{"type" => "text_question", "key" => "reminder_email",
#            "label" => "Email for due-date reminders",
#            "required" => true, "format" => "email"},
#          %{"type" => "button", "key" => "details_next",
#            "label" => "Continue", "outcome" => "details_submitted"}
#        ],
#        "diagnostics" => %{
#          "missing_variables" => [],
#          "undecidable_conditions" => []
#        }
#      }
#    }}
```

**Waiting.** The visitor has submitted the details screen and the host's
execution is waiting while the library issues a card number:

```elixir
Riddler.Journey.present(document, :waiting, root)
#=> {:ok, %{"state" => "waiting"}}
```

**The context replaced.** The card number is issued and the host sends its
context complete. The card is no longer pending, so the new context leaves
`"card_pending"` out, and it is gone from the root; the responses are
untouched:

```elixir
root = %{
  "context" => %{
    "returning" => "yes",
    "first_name" => "Ada",
    "card_pending" => true
  },
  "responses" => %{"reminder_email" => "ada@example.com"}
}

context = %{
  "returning" => "yes",
  "first_name" => "Ada",
  "card_number" => "2915 0001 2345"
}

Riddler.Journey.put_context(root, context)
#=> {:ok,
#    %{
#      "context" => %{
#        "returning" => "yes",
#        "first_name" => "Ada",
#        "card_number" => "2915 0001 2345"
#      },
#      "responses" => %{"reminder_email" => "ada@example.com"}
#    }}
```

**Done.** The execution has finished:

```elixir
Riddler.Journey.present(document, :done, root)
#=> {:ok, %{"state" => "done"}}
```

**The refusals.** A screen the document does not declare, a status outside
the three, and a context that is not a map:

```elixir
Riddler.Journey.present(document, {:screen, "card_pickup"}, root)
#=> {:error, :no_such_screen}

Riddler.Journey.present(document, :card_issued, root)
#=> {:error, :unknown_status}

Riddler.Journey.put_context(root, ["first_name", "Ada"])
#=> {:error, :context_not_a_map}
```

---

Noted 2026-10-20, bead rd-qs0. Two notes by addition, recorded with the
code half that makes them true, in one request. Nothing above is changed;
each paragraph says how a passage above is carried out.

**How a case states the status.** Section 5 names the capabilities, their
files and their answers; a case also has to state its input, and JSON has
no tuple and no atom. A `journey.present` case gives `document`, `root` and
`status`: `"waiting"` and `"done"` are the two bare statuses, `"screen"` is
`{:screen, key}` with the key under the input's own `"screen"`, the way a
`screens.resolve` case names its one screen, and any other value is handed
to `present/3` as itself, which is a status outside the three. A
`journey.put_context` case gives `root` and `context`, and the context may
be any JSON value. The corpus case schema's input description says the
same (`priv/schemas/corpus-case.schema.json`).

**One encoder, not two.** Section 3 says the screen's data form follows
the corpus runner's encoding rules. Those rules now sit in one internal
module, `Riddler.Encoding`, called by both the runner and
`Riddler.Journey`, so the form a `journey.present` case states and the form
`present/3` gives cannot drift apart. A `journey.present` answer is compared
as the function gives it, without passing through the encoder a second
time, so a key left an atom by `present/3` is a failing case.

---

Noted 2026-10-20. This record moves from `proposed` to `accepted`, its
Status line flipped in place and nothing else in it reworded; its row in
`docs/adr/README.md` reads accepted. The flip was decided by the conductor
under a standing consent, 2026-10-20.

It shipped in riddler 0.4.0, the commit tagged `v0.4.0` (`c4349b3`) and
published on Hex; its code half is `e17ed27`, and the 0.4.0 changelog's
`Added` section states both functions and both corpus capabilities. The
record says it "is written before any code it describes"; that code is now
`lib/riddler/journey.ex`. It was re-verified at the tag, every cite
re-located by anchor there; `main` is that commit. What was read:

- Decision 1: `Riddler.Journey` defines `present/3` and `put_context/2` and
  no other public function, and neither reads a store, starts a process or
  reads an execution.
- Decisions 2 and 3: `present/3` resolves `{:screen, key}` through
  `Riddler.Screens.resolve_screen/3`, passing its `{:error, :no_such_screen}`
  through; it answers `:waiting` and `:done` with the state alone, from
  clauses that do not read the document; and it answers any other status
  `{:error, :unknown_status}`. The screen is put in data form by
  `Riddler.Encoding.to_data/1`, with its diagnostics inside it.
- Decision 4: `put_context/2` puts the new `"context"` over the old one
  whole and refuses a context that is not a map, or is a struct,
  `{:error, :context_not_a_map}`; the private `submap/2` in
  `lib/riddler/screens.ex` still reads a context that is not a plain map as
  an empty one.
- Decision 5: `corpus/journey/present.json` and
  `corpus/journey/put_context.json` hold the cases, and
  `priv/schemas/corpus-case.schema.json` lists `journey.present` and
  `journey.put_context` among its capabilities.
- The typespecs in `lib/riddler/journey.ex` are the record's.
- The Context's cites stand: `resolve_screen/3`, "The root" in the
  `Riddler.Screens` moduledoc, "Nothing here decides transport, ..." in the
  Consequences of ADR-0001 and of ADR-0002, the explanation page "What
  Riddler is for" under "What it leaves to the host", and the first bullet of
  "Conventions" in `CLAUDE.md`.
- Every worked example was run at `c4349b3` and answers as written; its
  document is the one the README's basic usage admits.

**The encoder section 3 cites.** Section 3 cites the encoding rules as
`Riddler.Corpus`, "the one encoder", at `01c2261`. The note above of
2026-10-20, in its paragraph led "One encoder, not two.", records that the
rules now sit in `Riddler.Encoding`, called by the runner and by
`Riddler.Journey` alike; `Riddler.Corpus` keeps its section "the one
encoder", which hands each value to `Riddler.Encoding`, and its
`screens.resolve` run still encodes a single screen without its diagnostics
in its `{:ok, screen, _diagnostics}` clause. The rules are unchanged; this
note decides nothing.

---

## Amendment, 2026-11-18: the presented answer, the submit and a finding as a published wire contract

Status: accepted (2026-11-19, riddler 0.5.0)

Recorded 2026-11-18, bead rd-xikc. The status shapes a host passes - the
bare `{:screen, key}`, `:waiting` and `:done` unchanged, and beside them
`{:screen, key, opts}`, `{:waiting, info}` and `{:done, result}` - were
ruled by the operator, 2026-11-16, and so were the answer's new keys: a
`"moves"` on every screen answer, `"back"` false in it unless the host said
true, and `"reason"`, `"retry_after_ms"` and `"result"` only when the host
supplied them. That a question node in a presented screen may carry a
`"value"` was ruled by the operator, 2026-11-16. The submit's three keys,
a pure decoder for it in `Riddler.Journey` answering findings with
`submit.*` codes, and that comparing the submitted screen with the host's
own position is the host's check were decided by the conductor under a
standing consent, 2026-11-16. So were the schemas' draft, that they are
versioned with the package, that they enumerate the node types, and that
the fallback for an unknown node type is recorded here as the contract a
client is built to while how a client builds it stays open. The rest - the
refusals of a malformed status, the finding codes, what the decoder keeps
and drops, the finding's wire form, the schema file names, which node types
the enumeration lists, how a schema treats a key or a type it does not
name, and the corpus capability - is this entry's own, written 2026-11-18
at `proposed`.

Every cite below of the package as it stands is read at `b16dec4`. The
code half is separate requests (beads rd-k9t4 for the presented answer's
schema; rd-hzse for the submit's and the finding's schemas and the
decoder; rd-na05 for the waiting status; rd-7xg9 for the done status;
rd-82tm for the moves; rd-f2pr for the corpus and the export). Nothing
below is citable from `lib/` or `priv/` until they land, so what they add
is described here, not cited.

### What the record now decides

**The status gains three shapes beside the three it had.** Decision 2's
three values stand, and each gains a form that carries a map:

| Status | What the map may carry |
|---|---|
| `{:screen, key}` | - (unchanged) |
| `{:screen, key, opts}` | `"back"`, a boolean |
| `:waiting` | - (unchanged) |
| `{:waiting, info}` | `"reason"`, a string; `"retry_after_ms"`, a non-negative integer |
| `:done` | - (unchanged) |
| `{:done, result}` | the map is the result itself, any map JSON can carry |

The maps are string-keyed, as the root is. A key the map carries that the
table does not name for it is not read, and nothing of it reaches the
answer. A status that has one of these shapes but whose map is not a map,
or carries a named key of the wrong type - a `"back"` that is not a boolean,
a `"reason"` that is not a string, a `"retry_after_ms"` that is not an
integer or is below zero - is a status outside the shapes, and Decision 3's
table answers it on its row "anything else", `{:error, :unknown_status}`.
`{:screen, key, opts}` with a key the document does not declare is
`{:error, :no_such_screen}`, as `{:screen, key}` is.

`result` is the host's: it is carried onto the answer whole, in the data
form of Decision 3 (`Riddler.Encoding`, the one encoder, at `b16dec4`), and
nothing in it is read. That it holds only what JSON can carry once that
encoding has run is the host's to keep, as the context's is; `present/3`
checks that it is a map and nothing more. A struct is not a map here, as
it is not for `put_context/2` (Decision 4).

**The answer gains keys, each in one place.** Decision 3 says that the
answer's own keys are exactly `"state"` and `"screen"`, and that the
answer for waiting and the answer for done carry nothing else. This entry
answers those calls another way:

| Status | Answer |
|---|---|
| `{:screen, key}` or `{:screen, key, opts}`, a declared key | `{:ok, %{"state" => "screen", "screen" => screen, "moves" => moves}}` |
| `:waiting` | `{:ok, %{"state" => "waiting"}}`, unchanged |
| `{:waiting, info}` | `{:ok, %{"state" => "waiting"}}`, with `"reason"` and `"retry_after_ms"` beside `"state"` each only where `info` carries it |
| `:done` | `{:ok, %{"state" => "done"}}`, unchanged |
| `{:done, result}` | `{:ok, %{"state" => "done", "result" => result}}` |

`"moves"` sits at the answer root, beside `"screen"` and not inside it, and
every screen answer carries it, from either screen shape:

```json
{"outcomes": ["details_submitted"], "back": false}
```

`"outcomes"` is the `outcome` of each button among the presented screen's
`"nodes"`, in document order. A button is among them exactly when it is
shown: a button a condition hid is absent, and a container is replaced by
its winner, so a button inside a container is listed when its candidate won
and not otherwise (the `Riddler.Screens` moduledoc, "What resolution does
to a node", at `b16dec4`). A screen with no shown button lists `[]`.
`"back"` is `true` exactly when the host passed `{:screen, key, opts}` with
`"back"` true, and `false` otherwise. A client reads what it may submit
from `"moves"` and never derives it from the nodes.

`{:waiting, %{}}` answers exactly what `:waiting` answers, and
`{:screen, key, %{}}` exactly what `{:screen, key}` answers. `"result"` is
on a done answer only when the host passed `{:done, result}`; an empty map
passed so is carried as `{}`. `"screen"` is a key of the answer exactly
when `"state"` is `"screen"`, and `"moves"` too; `"reason"` and
`"retry_after_ms"` appear only on a waiting answer and `"result"` only on a
done one. For waiting and done the document is still not read.

**A question node may carry a `"value"`.** What a question node presents
of a response the root holds, a prefill or a default, and in what order,
is a later entry's on ADR-0002 to decide. This entry decides only that the
presented answer's schema below admits an optional `"value"` on a question
node of every enumerated question type but `secret_question`, and that a
`secret_question` node carries `"held"` and never `"value"`, as ADR-0002's
amendment, at `proposed`, headed "Amendment, 2026-11-16: a `secret_question` node type,
validated on plaintext and sealed by the host before it is stored" decides
under "A presented secret question carries `held` and never a value".

**A submit is a JSON object of three keys.** What a client sends back when
the visitor presses a button is:

```json
{"screen": "patron_details", "outcome": "details_submitted", "responses": {"reminder_email": "ada@example.com"}}
```

`"screen"` is the key of the screen the client was shown, a string;
`"outcome"` is the outcome of the button pressed, a string; `"responses"`
is what the visitor entered on that screen, an object keyed by question
key. All three are required; a screen with no question sends
`"responses": {}`.

**`Riddler.Journey.decode_submit/1` checks a submit's shape and nothing
else.** It takes the submit as decoded data - a host decodes the bytes it
received, and how they arrive is the transport's - and answers
`{:ok, submit}` or `{:error, findings}`. It is pure, as Decision 1 says of
the module's other two functions, it reads no document, and it never
raises on a value a client can send:

| The input | Finding |
|---|---|
| not a map, or a struct | `submit.not_an_object`, `field` nil |
| a map without `"screen"`, `"outcome"` or `"responses"` | `submit.missing_field`, its `field` naming the key |
| a map whose `"screen"` or `"outcome"` is not a string, or whose `"responses"` is not a map (a struct included) | `submit.invalid_field`, its `field` naming the key |

A submit that is not an object raises that one finding and nothing else;
otherwise every key is checked and each that fails raises one finding, in
the order `"screen"`, `"outcome"`, `"responses"`, so a client learns every
defect in one pass (the `Riddler.Finding` moduledoc: "Refusals return a
list of findings rather than the first one"). A submit finding's
`node_key` and `position` are nil. `{:ok, submit}` carries the string-keyed
map of exactly the three keys, each value as the client sent it; a key the
client sent beside them is dropped, not carried.

The decoder does not compare `"screen"` with the screen the host's
execution is at, and does not check that `"outcome"` is among the
`"moves"` the host presented: it reads no document and no execution, and
both are the host's checks before it validates the responses
(`Riddler.Screens.validate_screen/3,4`) and moves its execution on.
Decision 1's sentence that there is "no callback this package calls" stays
true: `decode_submit/1` is a third function a host calls, and it calls
nothing back.

The corpus holds `decode_submit/1` to its answers as `journey.decode_submit`,
one case file, `corpus/journey/decode_submit.json`, by Decision 5's
convention; an `{:ok, submit}` case states the submit's data form, and an
error case states its findings as every finding case does.

**A finding's wire form is its struct's data form.** A finding a host
sends a client - a submit refused by `decode_submit/1`, a screen refused by
`validate_screen/3,4` - is a JSON object of the five fields
`Riddler.Finding` defines (`defstruct` in `lib/riddler/finding.ex` at
`b16dec4`), every key present, as the one encoder writes a struct:

| Key | Value |
|---|---|
| `"code"` | a string |
| `"message"` | a string |
| `"field"` | a string, or `null` |
| `"node_key"` | a string, or `null` |
| `"position"` | `null`, or an object `{"line": n, "column": n}` of two integers each at least 1 |

A client switches on `"code"`, which does not change when the wording does
(the `Riddler.Finding` moduledoc, its `:code` bullet). The schema does not
enumerate the codes: `"code"` is a string, so a code a later release adds -
those ADR-0002's amendment of 2026-11-16 names among them - is a finding in
the same form. The unit a `"column"` counts is the one the
moduledoc names under `:position`, by the finding's code. This entry
changes no field and no message: the wire form is the data form the
encoder already gives a `Riddler.Finding`, written down. How a host
carries a list of findings to a client beside or instead of a presented
answer is the transport's. The corpus keeps comparing a finding by
`"code"`, `"field"` and `"node_key"` (`encode_findings/1` in
`lib/riddler/corpus.ex` at `b16dec4`).

**Three JSON Schemas, in `priv/schemas/`, draft-07.** They are:

- `presented-answer.schema.json`: the `{:ok, ...}` value of `present/3`,
  the map Decision 3 and this entry describe, its `"state"` one of the
  three, `"screen"` and `"moves"` required when the state is a screen,
  `"reason"`, `"retry_after_ms"` and `"result"` optional on their states;
- `submit.schema.json`: the submit above, its three keys required and
  typed;
- `finding.schema.json`: one finding in the wire form above.

They name JSON Schema draft 7, as the two schemas already there do and as
the corpus test holds them to (`test/riddler/corpus_test.exs` at
`b16dec4`, its test that both schemas name draft 7, "the highest draft the
validator knows"). None of the three names a file ending
`-document.schema.json`, because `test/packaging_test.exs` holds the
package to exactly one document schema. They ship in the package tarball
because `mix.exs`'s package `files:` names `priv/schemas` whole, and
`mix riddler.corpus` exports them beside the other two once the code half
adds them to the schemas `Riddler.Corpus` copies (its `@schema_files`,
which names the two at `b16dec4`).

**The schemas are versioned with the package.** A schema carries no
version of its own. It changes only in a release of this package, and that
release's changelog names the change. A client built to the schemas is
built to a riddler version, as a runtime in another language is built to
the tag it vendored the corpus from.

**No schema forbids a key it does not name.** An answer, a submit or a
finding that carries a key a later release adds still validates against an
earlier release's schema, so a client built to an earlier schema keeps
working against a later host for every key it already knew. A client that
refuses a key it does not know refuses later answers; that is the client's
choice, and the schema does not make it for it.

**The presented answer's schema enumerates the node types.** It lists, as
an enumeration, the node types a presented screen of that version can
carry: every type the registry names (`@types` in
`lib/riddler/screens/registry.ex` at `b16dec4`: `boolean_question`,
`button`, `choice_question`, `heading`, `text`, `text_question` and
`variant`) except `variant`, which resolution always replaces with its
winner or with nothing, so no presented screen carries one. A type the
registry gains, `secret_question` first, joins the enumeration in the
release whose code presents it. A node whose `type` is in the enumeration
is held to the fields its type names (each type module's `fields/0` under
`lib/riddler/screens/type/` at `b16dec4`) in their resolved form: no
`condition`, every template field a string. A node whose `type` is a string
outside the enumeration is not refused by the schema: the answer that
carries it still validates, so a client can meet it and follow the fallback
below rather than discard the whole answer. This is the presented answer's
counterpart of the screen document schema's choice not to enumerate the
types at all (`priv/schemas/screen-document.schema.json` at `b16dec4`, the
description of a node's `type`): there a validator older than a type must
not reject the document, and here a client must still be able to tell
which nodes it was built for.

**The fallback for a node type a client does not know.** A client that
meets, in a presented screen, a node whose `type` is not in the
enumeration of the schema it was built against does not render that node,
and does not let the visitor submit that screen from it. This package
renders nothing and sees no client, so it cannot enforce the rule; it is
stated here as the contract a client is built to. How a client tells the visitor, and what it offers instead, is the
client's.

**What stays open.** The transport (how an answer reaches a client and how
a submit comes back), identity (which visitor, which execution, how a
client names the Journey it resumes) and streaming stay open as ADR-0001's
Consequences leave them ("Nothing here decides transport, ..."), and as
Decision 6 keeps them. The schemas describe what crosses the wire, not the
wire.

### Typespecs

A contract for the code half, as the record's own typespecs are. Elixir's
typespecs cannot name a literal string key, so the keys are in the
comments.

```elixir
@typedoc "Where the host's execution is for the visitor."
@type status ::
        {:screen, screen_key :: term()}
        | {:screen, screen_key :: term(), screen_opts()}
        | :waiting
        | {:waiting, waiting_info()}
        | :done
        | {:done, result :: map()}

@typedoc ~s(Optionally "back" => boolean(). Other keys are not read.)
@type screen_opts :: map()

@typedoc """
Optionally "reason" => String.t() and "retry_after_ms" =>
non_neg_integer(). Other keys are not read.
"""
@type waiting_info :: map()

@typedoc """
"state" => "screen" | "waiting" | "done"; when "state" is "screen",
"screen" => screen() and "moves" => moves(); on a waiting answer,
optionally "reason" and "retry_after_ms"; on a done answer, optionally
"result".
"""
@type answer :: %{required(String.t()) => term()}

@typedoc ~s("outcomes" => [String.t()], "back" => boolean().)
@type moves :: %{required(String.t()) => [String.t()] | boolean()}

@typedoc ~s("screen" => String.t(), "outcome" => String.t(), "responses" => map().)
@type submit :: %{required(String.t()) => String.t() | map()}

@spec present(Riddler.Screens.Document.t(), term(), root()) ::
        {:ok, answer()}
        | {:error, :no_such_screen}
        | {:error, :unknown_status}

@spec decode_submit(term()) :: {:ok, submit()} | {:error, [Riddler.Finding.t()]}
```

`put_context/2`, `root()` and `screen()` are as Decision 4 and the record's
Typespecs give them.

### Worked examples

Patron registration, the document of the record's own worked examples:
one screen, `patron_details`, with a conditional greeting, a required
reminder email and a Continue button raising `details_submitted`. The
root is the returning visitor's, `%{"context" => %{"returning" => "yes",
"first_name" => "Ada"}}`.

**A screen, with its moves.** The answer is the record's screen example
with one key beside `"screen"`:

```elixir
Riddler.Journey.present(document, {:screen, "patron_details"}, root)
#=> {:ok,
#    %{
#      "state" => "screen",
#      "screen" => %{
#        "key" => "patron_details",
#        "title" => "Get your library card",
#        "nodes" => [...],
#        "diagnostics" => %{
#          "missing_variables" => [],
#          "undecidable_conditions" => []
#        }
#      },
#      "moves" => %{"outcomes" => ["details_submitted"], "back" => false}
#    }}
```

The nodes are the three of the record's screen example, unchanged.

**A screen the host lets the visitor go back from.**

```elixir
Riddler.Journey.present(document, {:screen, "patron_details", %{"back" => true}}, root)
#=> {:ok, %{"state" => "screen", "screen" => ..., "moves" =>
#      %{"outcomes" => ["details_submitted"], "back" => true}}}
```

**Waiting, with a reason and a retry hint.** The library is issuing the
card number:

```elixir
Riddler.Journey.present(
  document,
  {:waiting, %{"reason" => "card_number_pending", "retry_after_ms" => 5000}},
  root
)
#=> {:ok,
#    %{
#      "state" => "waiting",
#      "reason" => "card_number_pending",
#      "retry_after_ms" => 5000
#    }}

Riddler.Journey.present(document, {:waiting, %{"retry_after_ms" => -1}}, root)
#=> {:error, :unknown_status}
```

**Done, with a result.**

```elixir
Riddler.Journey.present(document, {:done, %{"card_number" => "EXAMPLE-CARD-0001"}}, root)
#=> {:ok, %{"state" => "done", "result" => %{"card_number" => "EXAMPLE-CARD-0001"}}}
```

`EXAMPLE-CARD-0001` is a placeholder, not a card number.

**A submit decoded.** The client posts the details screen:

```elixir
Riddler.Journey.decode_submit(%{
  "screen" => "patron_details",
  "outcome" => "details_submitted",
  "responses" => %{"reminder_email" => "ada@example.com"},
  "sent_at" => "2026-11-18T10:00:00Z"
})
#=> {:ok,
#    %{
#      "screen" => "patron_details",
#      "outcome" => "details_submitted",
#      "responses" => %{"reminder_email" => "ada@example.com"}
#    }}
```

`"sent_at"` is a key the client sent beside the three, and is dropped. A
submit with no outcome and a list where its responses belong raises both
findings:

```elixir
Riddler.Journey.decode_submit(%{"screen" => "patron_details", "responses" => ["ada@example.com"]})
#=> {:error,
#    [
#      %Riddler.Finding{code: "submit.missing_field", field: "outcome", message: ...},
#      %Riddler.Finding{code: "submit.invalid_field", field: "responses", message: ...}
#    ]}
```

The messages are the code half's, in the register of the existing
findings.

**A finding on the wire.** The reminder email refused by
`validate_screen/3` for its format, as a host sends it to a client:

```json
{
  "code": "response.format",
  "message": "...",
  "field": "format",
  "node_key": "reminder_email",
  "position": null
}
```

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the
rule stated above answers a call one way, and this entry answers the same
call another". Decision 3 answers `{:screen, key, opts}`, `{:waiting, info}`
and `{:done, result}` `{:error, :unknown_status}`, and says the answer's own
keys are exactly `"state"` and `"screen"`; this entry admits all three and adds
`"moves"`, `"reason"`, `"retry_after_ms"` and `"result"`. Decision 1 says
the module holds two functions; this entry adds a third.

### What is unchanged

A host that passes only the three bare statuses gets every waiting and done
answer of riddler 0.4.0 unchanged, and every screen answer unchanged but
for `"moves"` beside `"screen"`. What `"screen"` holds is unchanged by this
entry, its nodes and its diagnostics included. `put_context/2`, its
answers and its refusal are unchanged. `{:error, :no_such_screen}` and
`{:error, :unknown_status}` keep their meanings. `Riddler.Finding` gains no
field and no finding's message changes. `Riddler.Screens` and
`Riddler.Template` gain nothing here. The screen document schema and the
corpus case schema are unchanged except that the corpus case schema lists
`journey.decode_submit` among its capabilities once the code half lands.
Decision 6 stands: storage, the stepper, the transport and identity are the
host's, and nothing here stores, steps, transports or identifies. ADR-0002's
amendment of 2026-11-16 on `secret_question` is unchanged, and its
sentence that `Riddler.Journey` "gains no function and no argument" is
about that amendment's own work. The vocabulary is the record's:
`responses`, `context`, `outcome`, `writes`, `nodes`, and a question owns
its `answer_options`.

### What this does not decide

- Whether an outcome that two shown buttons raise is listed in `"outcomes"`
  once or once for each button.
- What a client sends to go back, when `"back"` is true. A submit carries
  an outcome; a request to go back is a later record's.
- Which button a host passes to `validate_screen/4` for a submit, which
  names an outcome rather than a button key.
- What `"moves"` lists for a shown button that carries no string
  `outcome`, which only a document `validate/1` refuses can hold.
- What a question node's `"value"` holds and in what order a response, a
  prefill and a default yield it.
- How a client's built-in handling of an unknown node type is built, and
  what it shows the visitor.
- The transport, identity and streaming.

---

Noted 2026-11-19. The amendment above headed "the presented answer, the
submit and a finding as a published wire contract" moves from `proposed` to
`accepted`, its Status line flipped in place and nothing else in it reworded.
The record's own Status stays accepted, and its row in `docs/adr/README.md`
is unchanged. The flip was decided by the conductor under a standing consent,
2026-11-19.

It shipped in riddler 0.5.0, the commit tagged `v0.5.0` (`e315ef2`) and
published on Hex; its code half is `9cdce58`, `72f8069`, `d69e6ed`, `e5b7413`,
`2e7c730` and `82bcc79`. It was re-verified at the tag, every cite
re-located by anchor there; `main` is that commit. What was read:

- `Riddler.Journey.present/3` has a clause for each of the six status
  shapes. A map of the wrong type, a `"back"` that is not a boolean, a
  `"reason"` that is not a string, a `"retry_after_ms"` that is not a
  non-negative integer and a `result` that is a struct each answer
  `{:error, :unknown_status}`; a key the table does not name is not read; and
  `{:screen, key, opts}` with a key the document does not declare answers
  `{:error, :no_such_screen}`.
- Every screen answer carries `"moves"` beside `"screen"`: `"outcomes"` is
  the outcome of each shown button in document order, a hidden button absent
  and a container's winning candidate's button listed, `[]` where none is
  shown, and `"back"` is true only when the host passed it true. `"reason"`,
  `"retry_after_ms"` and `"result"` appear only on their states, and
  `{:waiting, %{}}` and `{:screen, key, %{}}` answer what the bare forms
  answer.
- `Riddler.Journey.decode_submit/1` is the module's third public function. It
  answers `submit.not_an_object` alone for a value that is not a map or is a
  struct, and otherwise one finding per failing key in the order
  `"screen"`, `"outcome"`, `"responses"`, each with `node_key` and
  `position` nil; an accepted submit keeps exactly the three keys.
  `corpus/journey/decode_submit.json` holds it as `journey.decode_submit`.
- `presented-answer.schema.json`, `submit.schema.json` and
  `finding.schema.json` are in `priv/schemas/`, each naming draft 7 and none
  forbidding a key it does not name; `@schema_files` in
  `lib/riddler/corpus.ex` names all five schemas, and
  `test/packaging_test.exs` still holds the package to one document schema.
  The presented answer's schema holds a node of `heading`, `text`,
  `text_question`, `choice_question`, `boolean_question`, `secret_question`
  or `button` to its resolved fields, lets a node of any other string type
  through, admits `"value"` on every question type but `secret_question`, and
  refuses it there.
- `Riddler.Encoding` writes a `Riddler.Finding` with every key present, and
  `encode_findings/1` in `lib/riddler/corpus.ex` still compares a finding by
  `"code"`, `"field"` and `"node_key"`.
- Every worked example was run at `e315ef2` and answers as written, and a
  screen, a waiting and a done answer each validate against the presented
  answer's schema.

Four sentences are read, not changed:

- **The finding's five keys.** The table under "A finding's wire form is its
  struct's data form" lists five keys, and "What is unchanged" says
  `Riddler.Finding` "gains no field". ADR-0002's amendment of 2026-11-18,
  accepted in the same request, adds `author_message`, says that sentence is
  about this entry's own work, and says the form carries a sixth key from the
  release whose code adds the field; `finding.schema.json` at the tag
  requires all six.
- **What else this entry calls unchanged.** "What `"screen"` holds is
  unchanged by this entry", every screen answer of riddler 0.4.0 "unchanged
  but for `"moves"`", and "`Riddler.Screens` and `Riddler.Template` gain
  nothing here" are about this entry's own work. In 0.5.0 a question node
  gains `"held"` or `"value"`, `help` and `messages` under ADR-0002's two
  amendments of 2026-11-16 and 2026-11-18, and `Riddler.Screens` gains
  `seal_secrets/4` and `Riddler.Template` an internal `paths/1` under the
  first of them.
- **The corpus case schema.** "What is unchanged" says the corpus case schema
  is unchanged except that it lists `journey.decode_submit` among its
  capabilities. At the tag its capability enumeration also lists
  `screens.seal_secrets`, from ADR-0002's amendment of 2026-11-16
  (`be85db1`), and the descriptions of its `input` and its `capability`
  gained sentences naming the inputs and answers of the capabilities this
  entry and that amendment add: `opts`, `info` and `result` for
  `journey.present` (`2e7c730`, `d69e6ed`, `e5b7413`), the moves beside a
  screen (`2e7c730`) and `journey.decode_submit` (`72f8069`). A description
  constrains nothing, so the schema accepts what it accepted at `v0.4.0` but
  for the two capabilities.
- **The cross-cite.** The section headed by "A question node may carry a
  `"value"`" cites ADR-0002's amendment of 2026-11-16 "at `proposed`". That
  amendment moves to accepted in the same request, by the note of this date
  at the foot of ADR-0002.

This note decides nothing.

---

## Amendment, 2026-11-19: the back request, and a button's outcome is a string

Status: accepted (2026-11-20, riddler 0.6.0)

Recorded 2026-11-19, bead rd-h206. A second submit shape, `"screen"` with
`"back"` true and no outcome, in which unsubmitted input on the screen left
is dropped and earlier held responses are kept, shipping in riddler 0.6.0,
was ruled by the operator, 2026-11-19. That `validate/1` refuses a shown
button whose `outcome` is not a string with a new document finding in
riddler 0.6.0, so that a 0.x minor refuses what 0.5.0 admitted, was ruled by
the operator, 2026-11-19. That the back request is a shape this package
decodes and the host raises its own engine's event, with no store, stepper,
trail, process, transport, renderer or identity surface added here, was
ruled by the operator, 2026-11-19. The rest - how the decoder tells the two
shapes apart, what it answers for each, the finding codes, the new finding's
name and fields, and what the schemas and the corpus gain - is this entry's
own, written 2026-11-19 at `proposed`.

Every cite below of the package as it stands is read at `10fe9cd`. The code
half is separate requests (bead rd-9yqn for the decoder, its schema and its
corpus cases; bead rd-ms7n for the new document finding). Nothing below is
citable from `lib/`, `priv/` or `corpus/` until they land, so what they add
is described here, not cited.

### What the record now decides

**A client asks to go back with a second submit shape.** When the presented
answer's `"moves"` carries `"back"` true and the visitor asks to go back,
what the client sends is:

```json
{"screen": "card_delivery", "back": true}
```

`"screen"` is the key of the screen the client was shown, a string, as it is
in a submit; `"back"` is `true`. There is no `"outcome"`: going back presses
no button. There is no `"responses"` either: what the visitor entered on the
screen being left was never submitted, and it is dropped.

**`decode_submit/1` tells the two shapes apart by two keys.** A map that
carries no `"outcome"` and whose `"back"` is `true` is a back request. Every
other value is decoded exactly as riddler 0.5.0 decodes it, against the
three-key submit of the Amendment of 2026-11-18 above, whose table and
order of findings are unchanged. So:

| The input | Answer |
|---|---|
| a map with no `"outcome"`, `"back"` true, `"screen"` a string | `{:ok, %{"screen" => key, "back" => true}}` |
| a map with no `"outcome"`, `"back"` true, `"screen"` absent | `{:error, findings}`, the one finding `submit.missing_field`, its `field` `"screen"` |
| a map with no `"outcome"`, `"back"` true, `"screen"` not a string | `{:error, findings}`, the one finding `submit.invalid_field`, its `field` `"screen"` |
| any other value | the answer riddler 0.5.0 gives it |

`{:ok, back_request}` carries the string-keyed map of exactly `"screen"` and
`"back"`. A key the client sent beside them is dropped, not carried, as it
is for a submit, and that includes a `"responses"`: a client that sends what
the visitor had typed beside `"back"` true has it dropped by the decoder, so
none of it reaches the root. The finding codes are the three the submit
already has, in the same register; no code is added for the back request.
`node_key` and `position` are nil on every one, as they are on a submit's.

The two malformed shapes a client can send near a back request answer as
they do in riddler 0.5.0, because neither is a back request by the rule
above:

- **An outcome beside `"back"`.** A map carrying `"outcome"` is a submit,
  whatever its `"back"` holds, and is decoded as one: with `"screen"`,
  `"outcome"` and `"responses"` well formed it is `{:ok, submit}` with
  `"back"` dropped as a key beside the three, and otherwise it raises the
  submit's findings. A client that means to go back sends no outcome.
- **A `"back"` that is not `true`.** A map with no `"outcome"` whose
  `"back"` is absent, `false` or any value other than `true` is a submit with
  no outcome, and raises `submit.missing_field` on `"outcome"`, with the
  submit's other findings, as it does today.

Only a map that carries no `"outcome"` and `"back"` true answers otherwise
than in riddler 0.5.0, which answered it `submit.missing_field` on
`"outcome"`, with a finding for each of its other keys that failed
(`decode_submit/1` in `lib/riddler/journey.ex` at `10fe9cd`).

The decoder reads no document and no execution, as Decision 1 and the
Amendment of 2026-11-18 say of it. It does not check that the host presented
`"back"` true for that screen, as it does not check that an outcome is among
the presented `"outcomes"`, and it does not compare `"screen"` with the
screen the host's execution is at.

**The host raises its engine's back event, and this package holds no
trail.** Which screen going back reaches, whether it is allowed from where
the execution is, and how the engine records where the visitor has been are
the host's workflow engine's, under Decision 6's stepper. This package keeps
no trail of screens, no history and no count of steps, and gains no function
that moves a Journey. A host that decodes a back request raises its engine's
event, and then passes `present/3` the status its engine answers, as for any
step.

**The responses already held are kept.** A back request changes nothing in
the root. The root's `"responses"` - what the visitor submitted on earlier
screens, the screen gone back to included - stay as they are, and nothing in
this package removes one; `put_context/2` leaves them untouched (Decision 4).
What a question node presents of a response the root holds stays the open
item it was (below).

**A shown button's `outcome` is a string, and `validate/1` refuses one that
is not.** The presented answer's schema already types a button's
`"outcome"` a string, and each item of `"outcomes"` too
(`priv/schemas/presented-answer.schema.json` at `10fe9cd`, the button's
conditional and the `"moves"` object). The screen document schema does not:
a field a type names other than a choice question's `answer_options` is
"the type's own and is carried through untouched" (its node description,
`priv/schemas/screen-document.schema.json` at `10fe9cd`), so `admit/1`
carries a button's `outcome` as written. And `validate/1` does not check its
type: a
button needs the field (`Riddler.Screens.Type.Button.fields/0` at
`10fe9cd`, which names `outcome` required, raising `document.missing_field`
when it is absent), and `document.duplicate_outcome` compares only the
outcomes that are strings (the `Riddler.Screens.Document` moduledoc, its
`document.duplicate_outcome` bullet, at `10fe9cd`). From riddler 0.6.0
`validate/1` raises a new finding:

- `document.invalid_outcome` - a button's `outcome` is there and is not a
  string, `null` included. One finding per such button, its `field`
  `"outcome"` and its `node_key` the button's key; it is raised with the
  button's other field findings, so it comes before any
  `document.duplicate_outcome` on the screen. A button with no `outcome` is
  still `document.missing_field`, and is not this finding too.

The code is named in the register of `document.invalid_writes`,
`document.invalid_style` and `document.invalid_validates`, the three
findings a button already raises for a field that is there and of the wrong
type (`Riddler.Screens.Type.Button.validate/1` at `10fe9cd`). `document.duplicate_outcome`
keeps comparing string outcomes only; a button carrying the new finding is
not compared.

**So `"moves"` never meets a button without a string outcome.** For a
document `validate/1` accepts, every shown button's outcome is a string, and
`"outcomes"` lists it. `present/3` does not validate the document it is
handed; for a document `validate/1` refuses, it lists only the outcomes that
are strings, as it does at `10fe9cd` (the private `outcomes/1` in
`lib/riddler/journey.ex`), and nothing here changes that.

**The schemas and the corpus.** `submit.schema.json` describes the back
request beside the submit, in the release whose code decodes it, as a shape
of the two keys required, `"screen"` a string and `"back"` the constant
`true`; it forbids no key it does not name, as no schema here does. The
corpus holds the back request to its answers in the existing
`journey.decode_submit` capability and its one case file,
`corpus/journey/decode_submit.json`, and holds `document.invalid_outcome` in
the cases `validate/1` is already held to. No capability is added. The
presented answer's schema is unchanged: `"moves"` already carries `"back"`.
The screen document schema is unchanged too: a button whose `outcome` is
not a string is still a document, admitted and then refused by `validate/1`,
as its description says of everything a document can be wrong about.

### Typespecs

A contract for the code half, as the record's own typespecs are.

```elixir
@typedoc ~s("screen" => String.t(), "outcome" => String.t(), "responses" => map().)
@type submit :: %{required(String.t()) => String.t() | map()}

@typedoc ~s("screen" => String.t(), "back" => true.)
@type back_request :: %{required(String.t()) => String.t() | true}

@spec decode_submit(term()) ::
        {:ok, submit() | back_request()} | {:error, [Riddler.Finding.t()]}
```

`present/3`, `put_context/2` and the status shapes are as the Amendment of
2026-11-18 gives them.

### Worked examples

Patron registration, the document of the record's own worked examples with a
second screen after `patron_details`: `card_delivery`, where the visitor
chooses how the library card reaches them, a choice question
`delivery_method` and a Continue button raising `delivery_chosen`. The
visitor has submitted `patron_details`, so the root holds
`%{"reminder_email" => "ada@example.com"}` under `"responses"`, and the host
presents `card_delivery` with `"back"` true:

```elixir
Riddler.Journey.present(document, {:screen, "card_delivery", %{"back" => true}}, root)
#=> {:ok, %{"state" => "screen", "screen" => ..., "moves" =>
#      %{"outcomes" => ["delivery_chosen"], "back" => true}}}
```

**A back request decoded.** The visitor picks a delivery method, then
presses Back before Continue. The client sends what the visitor had picked
beside the request, and the decoder drops it:

```elixir
Riddler.Journey.decode_submit(%{
  "screen" => "card_delivery",
  "back" => true,
  "responses" => %{"delivery_method" => "mail"}
})
#=> {:ok, %{"screen" => "card_delivery", "back" => true}}
```

The host raises its engine's back event; its engine answers that the
execution is at `patron_details` again, and the host presents that screen.
The root's responses still hold `"reminder_email"`, and `"delivery_method"`
never reached them.

**Near a back request.** An outcome beside `"back"` is a submit, and a
`"back"` that is not `true` is a submit with no outcome:

```elixir
Riddler.Journey.decode_submit(%{
  "screen" => "card_delivery",
  "back" => true,
  "outcome" => "delivery_chosen",
  "responses" => %{"delivery_method" => "mail"}
})
#=> {:ok,
#    %{
#      "screen" => "card_delivery",
#      "outcome" => "delivery_chosen",
#      "responses" => %{"delivery_method" => "mail"}
#    }}

Riddler.Journey.decode_submit(%{"screen" => "card_delivery", "back" => "yes"})
#=> {:error,
#    [
#      %Riddler.Finding{code: "submit.missing_field", field: "outcome", message: ...},
#      %Riddler.Finding{code: "submit.missing_field", field: "responses", message: ...}
#    ]}

Riddler.Journey.decode_submit(%{"back" => true})
#=> {:error,
#    [%Riddler.Finding{code: "submit.missing_field", field: "screen", message: ...}]}
```

**A button whose outcome is not a string.** The details screen's Continue
button written with a number where its outcome belongs:

```elixir
%{"type" => "button", "key" => "details_next",
  "label" => "Continue", "outcome" => 1}
```

The document is admitted, and `validate/1` refuses it:

```elixir
Riddler.Screens.Document.validate(document)
#=> {:error,
#    [
#      %Riddler.Finding{code: "document.invalid_outcome", field: "outcome",
#        node_key: "details_next", message: ...}
#    ]}
```

The messages are the code half's, in the register of the existing findings.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the
rule stated above answers a call one way, and this entry answers the same
call another". The Amendment of 2026-11-18 answers a map with no
`"outcome"` and `"back"` true with `submit.missing_field` findings, and
this entry answers it `{:ok, back_request}`. `validate/1` accepts a document
whose button carries an `outcome` that is not a string, and this entry
refuses it; a new refusal is, in the README's words, a sufficient reason for
an amendment.

### What is unchanged

Every value riddler 0.5.0's `decode_submit/1` decodes, other than a map
with no `"outcome"` and `"back"` true, answers as it does there: the
three-key submit, its findings and their order, and the dropping of a key
beside the three. `present/3`, the status shapes, the answer and its
`"moves"` are unchanged, and so is `put_context/2`. A document that declares
a button its host's engine treats as going back - a button raising an
outcome, with `validates` false so that pressing it does not validate the
screen (the `Riddler.Screens.Type.Button` moduledoc at `10fe9cd`) - is
unchanged, and pressing it sends a submit, not a back request.
`Riddler.Finding` gains no field. Every document finding `validate/1` raises
in 0.5.0 keeps its code and its meaning. Decision 6 stands: storage, the
stepper, the transport and identity are the host's, and nothing here stores,
steps, transports or identifies. No dependency is added. The vocabulary is
the record's: `responses`, `context`, `outcome`, `writes`, `nodes`, and a
question owns its `answer_options`.

### What this decides of the open items

Of the items the Amendment of 2026-11-18 lists under "What this does not
decide", two are decided here and the bullets there are not reworded:

- "What a client sends to go back, when `"back"` is true" is the back
  request above.
- "What `"moves"` lists for a shown button that carries no string
  `outcome`" is answered by the refusal above: no document `validate/1`
  accepts holds one, and for one it refuses `"outcomes"` lists only the
  string outcomes.

### What this does not decide

- Whether an outcome that two shown buttons raise is listed in `"outcomes"`
  once or once for each button.
- Which button a host passes to `validate_screen/4` for a submit.
- What a question node's `"value"` holds and in what order a response, a
  prefill and a default yield it, and so what the screen gone back to shows
  of the responses held for it.
- How a client's built-in handling of an unknown node type is built, and
  what it shows the visitor.
- Going back across a boundary the host's engine draws inside a Journey.
- The transport, identity and streaming.

---

Noted 2026-11-20, bead rd-qulg, and two items carried out of the reviews
of the two amendments above. Five notes by addition, each read against `main`
at `f745baa`. Nothing above is changed; each paragraph below says what the
text above means now. Where a note speaks of `validate/1` refusing a button
whose `outcome` is not a string, that is `document.invalid_outcome`, which is
on `main` and ships in riddler 0.6.0: `@version` in `mix.exs` at `f745baa` is
still 0.5.0.

- **An outcome two shown buttons raise is listed once.** The Amendments of
  2026-11-18 and 2026-11-19 each list, under "What this does not decide",
  whether such an outcome is listed in `"outcomes"` once or once for each
  button; the bullets are not reworded. The code answers it, and has since
  riddler 0.5.0 (`2e7c730`, in `v0.5.0`): the private `outcomes/1` in
  `lib/riddler/journey.ex` lists each string outcome once, at its first
  button in the screen's order (`uniq: true`), and the `Riddler.Journey`
  `@doc` for the answer says no outcome is listed twice. For a document
  `validate/1` accepts the two readings give one list, because
  `document.duplicate_outcome` refuses two buttons a screen can show together
  that raise one outcome (the `Riddler.Screens.Document` moduledoc at
  `f745baa`), so there is one entry per shown button. For a document
  `validate/1` refuses, the list is the code's once-each reading, and the
  presented answer's schema agrees with it: `"outcomes"` there is
  `uniqueItems` (`priv/schemas/presented-answer.schema.json` at `f745baa`).
  The moves paragraph's "the outcome of each button among the presented
  screen's `"nodes"`, in document order" is read so: each outcome once, at
  its first button. `test/riddler/journey_test.exs` holds it in "lists an
  outcome once for a document validate/1 refuses". This note decides
  nothing the code did not already do.
- **The presented answer's per-type holds are met by the answer for a
  document `validate/1` accepts.** `present/3` takes an admitted document and
  does not validate it, and `admit/1` carries a button's `outcome` as
  written. Run at `f745baa`, a document with one button whose `outcome` is
  `5` and another whose `outcome` is a string is refused by `validate/1`; its
  `present/3` answer carries the button with `"outcome"` as `5` among the
  screen's `"nodes"`, and that answer does not satisfy the presented answer's
  schema, whose button branch types `"outcome"` a string. Its `"moves"` still
  does: `outcomes/1` lists the string outcomes only (the Amendment of
  2026-11-19, "So `"moves"` never meets a button without a string outcome").
  The same document with only its string-outcome button answers a screen that
  satisfies the schema. So the schema's holds on a node of a known type
  describe what a validated document presents, and for a button's `outcome`
  an admitted document `validate/1` refuses is outside them. From 0.6.0 that
  document is one `validate/1` refuses with `document.invalid_outcome`, so a
  host that validates before it presents never meets the difference.
- **"A struct is not a map here" holds for the screen form's `opts` and the
  waiting form's `info` as it does for the done form's `result`.** The
  sentence stands in the paragraph on the `{:done, result}` form only, and
  the code applies it to all three: `back/1` and `waiting_data/1` in
  `lib/riddler/journey.ex` each carry `not is_struct/1` on the map clause, so
  `{:screen, key, opts}` with a struct `opts` and `{:waiting, info}` with a
  struct `info` answer `{:error, :unknown_status}`, as `{:done, result}` with
  a struct does, and the `Riddler.Journey` `@doc` says "a struct included" of
  each. `test/riddler/journey_test.exs` holds the three: "refuses opts that
  are not a map or carry a back that is not a boolean" and "refuses an info
  that is not a map or carries a named key of the wrong type" each name a
  `URI` struct, and so does the done form's test, "refuses a result that is not a map". The refusal is the
  `{:error, :unknown_status}` of Decision 3's row "anything else".
- **The corpus case schema.** The Note of 2026-11-19 cites `be85db1` for the
  `screens.seal_secrets` enum entry only. That commit also added a sentence
  naming the capability's inputs and the fixed test sealer to the
  description of `input`, and a sentence naming its answer to the description
  of `capability`, in `priv/schemas/corpus-case.schema.json`. So those two
  descriptions' sentences for `screens.seal_secrets` are `be85db1`'s, beside
  the four commits that note names for the sentences about
  `journey.present` and `journey.decode_submit`. It was a gap in what the
  note cites and not in what it says: a description constrains nothing, and
  the schema accepts what it accepted at `v0.4.0` but for the two
  capabilities.
- **The submit schema's back request shape names `outcome` only to keep it
  out.** In `priv/schemas/submit.schema.json` at `f745baa` the shape for the
  back request names `outcome` once, under `not` with `required`, so a map
  that carries an `"outcome"` key, `null` included, does not satisfy it; it
  does not list `outcome` among its properties and does not require it. The
  submit shape requires `"outcome"` as a string, so no value satisfies both
  shapes and the two stay disjoint under `oneOf`. That is what lets the
  schema accept exactly what `decode_submit/1` answers `{:ok, _}` for: a map
  with no `"outcome"`, `"back"` true and a string `"screen"` is a back
  request, and a map with a string `"screen"`, a string `"outcome"` and a
  `"responses"` map is a submit, whatever else either carries. This was run
  at `f745baa` over every combination of a `"screen"` that is a string, an
  integer or absent, an `"outcome"` that is a string, `null`, an integer or
  absent, a `"back"` that is `true`, `false`, a string or absent, and a
  `"responses"` that is an object, an array or absent: the schema accepts a
  value exactly when `decode_submit/1` does. The Amendment of 2026-11-19 says
  the back request's shape "forbids no key it does not name"; it names
  `outcome`, so that holds.

This note decides nothing.

---

Noted 2026-11-20. The amendment above headed "the back request, and a
button's outcome is a string" moves from `proposed` to `accepted`, its Status
line flipped in place and nothing else in it reworded. The record's own
Status stays accepted, and its row in `docs/adr/README.md` is unchanged. The
flip was decided by the conductor under a standing consent, 2026-11-20.

It shipped in riddler 0.6.0, the commit tagged `v0.6.0` (`ebe975b`) and
published on Hex; its code half is `88648b0` (the decoder, its schema and its
corpus cases) and `f745baa` (the document finding). It was re-verified at the
tag, every cite re-located by anchor there; `main` is that commit. What was
read:

- `Riddler.Journey.decode_submit/1` answers each row of the amendment's
  table as written: a map with no `"outcome"`, `"back"` true and a string
  `"screen"` is `{:ok, %{"screen" => key, "back" => true}}`, every other key
  dropped, a `"responses"` included; with `"screen"` absent it is the one
  `submit.missing_field` on `"screen"`, and with `"screen"` not a string the
  one `submit.invalid_field` on `"screen"`, each with `node_key` and
  `position` nil. The private `back_request?/1` is the two-key rule, `"back"`
  exactly `true` and no `"outcome"` key.
- The two malformed shapes answer as in riddler 0.5.0: a map carrying
  `"outcome"` beside `"back"` true is decoded as a submit, `"back"` dropped
  (with `"outcome"` `null` it raises `submit.invalid_field` on `"outcome"`),
  and a `"back"` that is `false`, a string or absent leaves a map with no
  `"outcome"` a submit raising `submit.missing_field` on `"outcome"` with its
  other findings. A value that is not a map, or is a struct, still answers
  `submit.not_an_object` alone.
- `Riddler.Screens.Type.Button.validate/1` raises `document.invalid_outcome`
  for an `outcome` that is there and is not a string, `null` included (an
  admitted button keeps `outcome: nil`), its `field` `"outcome"` and its
  `node_key` the button's key, one per such button, beside
  `document.invalid_writes`, `document.invalid_style` and
  `document.invalid_validates`. A button with no `outcome` raises
  `document.missing_field` alone. Run at `ebe975b`, a screen with two
  buttons sharing a string outcome and a third whose `outcome` is `7` gives
  `document.invalid_outcome` before `document.duplicate_outcome`, and two
  buttons whose `outcome` is `7` give one `document.invalid_outcome` each and
  no `document.duplicate_outcome`. The `Riddler.Screens.Document` moduledoc
  lists the new finding and its `document.duplicate_outcome` bullet says a
  button raising it is not compared.
- `present/3` and `put_context/2` are as they were at `10fe9cd`: every change
  to `lib/riddler/journey.ex` since then serves the back request -
  `decode_submit/1` and its private helpers (the new `back_request?/1`, and a
  `shape` argument on `submit_findings`), the `back_request` type, and the
  moduledoc's back-request paragraph - and the private `outcomes/1` still
  lists only the
  outcomes that are strings. `Riddler.Finding` is unchanged, and the only
  change to `mix.exs` is `@version`.
- `priv/schemas/submit.schema.json` is a `oneOf` of the submit and the back
  request, the back request requiring `"screen"` a string and `"back"` the
  constant `true`; the dated Note above of this date, in its bullet on the
  back request shape, reads how it names `outcome`. The presented answer's
  schema and the screen document schema are unchanged since `10fe9cd`; the
  corpus case schema's capability enumeration is unchanged and only the
  description of `capability` gained the back request.
- `corpus/journey/decode_submit.json` holds the back request in the existing
  `journey.decode_submit` capability, and `corpus/screens/admit.json` holds
  `document.invalid_outcome`; no capability is added.
- The `back_request` and `submit` types and the `@spec` of `decode_submit/1`
  in `lib/riddler/journey.ex` are the record's; their `@typedoc` text is the
  code's own wording and constrains nothing.
- Every worked example was run at `ebe975b` and answers as written.

Two sentences are read, not changed:

- **What is described and not cited.** The amendment says nothing it adds is
  "citable from `lib/`, `priv/` or `corpus/` until they land". Both have
  landed, at the commits above, and the cites in this note are to them.
- **Its own status.** The amendment's opening paragraph calls its own part
  "written 2026-11-19 at `proposed`". It was written so; it now reads
  accepted, by this note.

This note decides nothing.

---

## Amendment, 2026-11-23: who may see and step a Journey, its scope, and the progress a host supplies

Status: accepted (2026-11-23, riddler 0.7.0)

Recorded 2026-11-23, bead rd-xea9. That the host contract for who may see
and step a Journey lives in this package as three modules,
`Riddler.Journey.Scope`, `Riddler.Journey.Access` and
`Riddler.Journey.Host`, shipping in riddler 0.7.0, and that a transport
built later consumes `Access` and `Host` as they are, was ruled by the
operator, 2026-11-23. So were: that a scope is one pair of strings, a kind
and an id, the kinds open, fixed when the Journey starts and never
interpreted here; that the host stores it on its own execution record and
this package stores nothing; that the scope kind a Path expects is
declared on the host's own Path record and checked by a pure function
here, with no change to the document format; that a renderer asks on
mount, on every submit and on every back, and that a Journey that does not
exist and a Journey that is not the asker's get one and the same refusal;
that progress is a screen option the host supplies, drawn only when it is
there, and that skip stays an authored button with no generic skip; and
that a renderer is a separate package and this one ships none. The rest -
the callbacks' names and what each answers, the refusals' spellings, what
the pure check does with an answer that is not `true`, the progress
option's shape and where it sits in the answer, and the corpus
capabilities - is this entry's own, written 2026-11-23 at `proposed`.

Every cite below of the package as it stands is read at `ba33a99`. The code
half is separate requests (bead rd-u3qf for the scope; rd-4bn8 for the
access behaviour, its check and the kind check; rd-1l4y for the host
behaviour; rd-w87s for progress). Nothing below is citable from `lib/`,
`priv/` or `corpus/` until they land, so what they add is described here,
not cited.

### What the record now decides

**A Journey has a scope: one kind and one id, both strings.**
`Riddler.Journey.Scope` is a struct of two fields, `kind` and `id`, each a
string of at least one byte. The kinds are open: `"patron"`, `"branch"` and
any other string a host names are all kinds, and this package lists none.
Neither string is read for what it means - not trimmed, not case-folded,
not parsed, not looked up - and two scopes are the same scope exactly when
both strings are equal byte for byte.

| Function | Answer |
|---|---|
| `Scope.new(kind, id)`, both strings of at least one byte | `{:ok, %Scope{kind: kind, id: id}}` |
| `Scope.new(kind, id)`, anything else | `{:error, :invalid_scope}` |
| `Scope.to_data(scope)` | `%{"kind" => kind, "id" => id}` |
| `Scope.from_data(data)`, a map whose `"kind"` and `"id"` are strings of at least one byte | `{:ok, %Scope{}}`, every other key of the map not read |
| `Scope.from_data(data)`, anything else, a struct included | `{:error, :invalid_scope}` |

`:invalid_scope` is spelled in the register of `:context_not_a_map`
(Decision 4). The data form is what a host keeps; how and where is the
host's, as Decision 6 says of storage.

**The scope is fixed when the Journey starts.** The host chooses it when it
starts the execution and keeps it on its own execution record beside
whatever else it keeps there. `Scope` has no function that changes a
scope, and no function here reads an execution to find one: the host
supplies the scope on every call that needs it. How a host's storage keeps
the scope for an execution it starts from another is the storage's, and
not this record's.

**`Riddler.Journey.Access` is the behaviour a host implements to say who
belongs to a scope.** Who is asking is the host's to represent, and is
called the actor below; this package passes it through and never reads it.

| Callback | What the host answers |
|---|---|
| `member?(actor, scope)` | `true` when the actor belongs to the scope, `false` otherwise |
| `scopes(actor)` | the scopes the actor belongs to, a list of `Scope` structs, for a host or a renderer that lists the Journeys an actor may resume |
| `allowed?(actor, scope, operation)`, optional | `true` when the actor may take that operation in that scope, `false` otherwise |

A host keeps `member?/2` and `scopes/1` in agreement: a scope is in
`scopes(actor)` exactly when `member?(actor, scope)` is `true`. This package
cannot check that, and does not call `scopes/1` itself.

**`Access.check/4` is the one question a renderer asks.**
`Riddler.Journey.Access.check(access, actor, scope, operation)` takes the
host's module implementing `Access`, the actor, the Journey's scope as the
host holds it, and the operation, one of `:present`, `:submit` and `:back`. It
answers `:ok` or `{:error, :no_such_journey}`, and nothing else:

| The call | Answer |
|---|---|
| `member?(actor, scope)` answers `true`, and `access` does not export `allowed?/3` | `:ok` |
| `member?(actor, scope)` answers `true`, and `allowed?(actor, scope, operation)` answers `true` | `:ok` |
| `member?/2` or `allowed?/3` answers anything other than `true`, `false` included | `{:error, :no_such_journey}` |
| `scope` not a `Scope` struct, `operation` outside the three, or `access` not an atom naming a module that exports `member?/2` | `{:error, :no_such_journey}` |

What `access` exports is read after `Code.ensure_loaded/1` on it, in every
row above, so a module not yet loaded is not taken for one that does not
export the callback; an `access` that is not an atom is refused without
being loaded. `allowed?/3` is called only after `member?/2` has answered
`true`. The refusal is spelled in the register of `:no_such_screen`
(Decision 3), and it does not say why: a renderer that asks for a Journey
that is not the actor's is answered exactly as it would be for a Journey
that does not exist, so a refusal tells the asker nothing about which
Journeys exist. Every doubt is a refusal: an answer that is not exactly
`true` refuses.

`check/4` is pure in this package's sense: it keeps no state, starts no
process and reads no store or execution. It calls the host's two callbacks
and nothing else, and what they read to answer is the host's. It does not
rescue a callback that raises: a callback that raises is the host's
defect, and this package does not rescue to a default (`CLAUDE.md`,
"Conventions", the first bullet).

**The scope kind a Path expects is the host's to declare and this
package's to check.** A host's Path record - its own, wherever it keeps
its Paths - names the one scope kind a Journey of that Path takes. The
document format does not change: no screen document carries a scope kind,
and `Riddler.Screens.Document.admit/1` and `validate/1` read none.
`Riddler.Journey.Access.check_kind(scope, expected_kind)` answers `:ok` when
`scope` is a `Scope` whose `kind` equals `expected_kind` byte for byte, and
`{:error, :wrong_scope_kind}` otherwise, an `expected_kind` that is not a
string of at least one byte included. It is pure and calls nothing. A host
calls it before it starts an execution, with the kind from its Path record;
what it tells the visitor when the answer is a refusal is its own.

**`Riddler.Journey.Host` is the behaviour for the host's own loop.** A
renderer drives any host through the same four callbacks, and this package
calls none of them: it steps nothing, keeps nothing and moves no Journey,
as Decision 6 says of the stepper. The Journey is named by a string the
host chooses, which this package never reads.

| Callback | What the host answers |
|---|---|
| `start(path, scope)` | `{:ok, journey, answer}` for the Journey it started, or `{:error, :no_such_journey}` |
| `present(journey)` | `{:ok, scope, answer}`, the Journey's scope beside where it is, or `{:error, :no_such_journey}` |
| `submit(journey, submit)` | `{:ok, answer}`, `{:error, findings}`, or `{:error, :no_such_journey}` |
| `back(journey, back_request)` | `{:ok, answer}`, `{:error, findings}`, or `{:error, :no_such_journey}` |

`answer` is what `Riddler.Journey.present/3` answers inside `{:ok, ...}`
for the status the host's engine gives; `submit` and `back_request` are
what `Riddler.Journey.decode_submit/1` answers inside `{:ok, ...}`; the
findings are `Riddler.Finding` structs, a submit's refused by
`decode_submit/1` or a screen's refused by
`Riddler.Screens.validate_screen/3,4`. `start/2` answers the refusal for a
Path the host does not have and for a scope whose kind is not the Path's;
the three others answer it for a Journey the host does not have. The
refusal is the one `check/4` gives, so a renderer shows one thing for
both. `present/1` answers the scope so that a renderer has it for its
check on mount, and holds it for the checks after, since a scope does not
change once the Journey starts.

**What a renderer asks, and when.** A renderer asks `check/4` with the
Journey's scope:

- before a start, with `:present` and the scope the Journey is to be
  started under, before `start/2` is called, so that no Journey is
  started under a scope the actor does not belong to;
- on mount, with `:present`, after `present/1` and before anything of the
  answer is shown;
- on every submit, with `:submit`, before `submit/2` is called;
- on every back, with `:back`, before `back/2` is called.

On `{:error, :no_such_journey}` it shows the one refusal, shows nothing of
the Journey, and calls no callback that would start or step it. It asks
again on every submit and every back rather than once, because whether an
actor belongs to a scope is the host's, and can change while a Journey is
open.
This package renders nothing and sees no renderer, so it cannot enforce
the order; it is stated here as the contract a renderer is built to, as
the fallback for an unknown node type is in the Amendment of 2026-11-18
above.

**Progress is a screen option the host supplies.** The screen status's map
(`{:screen, key, opts}`, the Amendment of 2026-11-18 above) gains a second
key beside `"back"`:

| Key | Value |
|---|---|
| `"progress"` | a map of `"step"` and `"of"`, each an integer of at least 1, with `"step"` not above `"of"` |

Where the host passes it, the screen answer carries it at the answer root,
beside `"screen"` and `"moves"`, as `%{"step" => n, "of" => m}`, and a key
the progress map carries beside those two is not read and not carried.
Where the host does not pass it, the answer has no `"progress"` key. A
`"progress"` that is not a map, or a struct, or lacks `"step"` or `"of"`, or
carries one that is not an integer, below 1, or a `"step"` above `"of"`,
makes the status one outside the shapes, and Decision 3's table answers it
on its row "anything else", `{:error, :unknown_status}`, as a `"back"` that
is not a boolean is answered (the private `back/1` in
`lib/riddler/journey.ex` at `ba33a99`). This package does not count steps
and does not compute progress: how far through a Path a visitor is, is the
host's engine's to know. A renderer draws progress only when the answer
carries it.

**Skip stays an authored button.** A screen a visitor may leave without
filling it carries a button raising its own outcome with `validates` false,
as a Back button does (the `Riddler.Screens.Type.Button` moduledoc at
`ba33a99`, "the opt-out is what lets a Back button leave a half-filled
screen without an error"). There is no generic skip: `"moves"` gains no key
for one, and no submit shape is added for one.

**The schemas and the corpus.** The presented answer's schema admits an
optional `"progress"` object on a screen answer, its `"step"` and `"of"`
integers of at least 1, in the release whose code presents it. The scope,
the access check and the kind check are held to the corpus by three new
capabilities, by Decision 5's convention, each with one case file. Each
existing capability id names an area and a function of it, as
`journey.present` names `present/3` and `screens.admit` names `admit/1`
(the enumeration under `capability` in
`priv/schemas/corpus-case.schema.json` at `ba33a99`), and the new ids
follow it: `journey.from_data` (`corpus/journey/from_data.json`,
`Scope.from_data/1`), `journey.check` (`corpus/journey/check.json`,
`check/4`) and `journey.check_kind` (`corpus/journey/check_kind.json`,
`check_kind/2`). Their input and answer are not `present/3`'s, so they are
capabilities of their own. The corpus case schema's capability enumeration
gains the three, and the description beside it, which says what each
capability exercises, gains a sentence for each; the description of a
case's input says what each of the three takes, as it does for the
existing ones.

A `journey.check` case runs against fixed test access modules the runner
supplies, as a `screens.seal_secrets` case runs against the one test
sealer, and a case states its answer as `{"ok": true}` or as
`{"error": "no_such_journey"}`. Its input carries `access`, `actor`,
`scope` and `operation`. `actor` is handed over as the case states it, any
JSON value. `scope` is handed over as the `Scope` that `Scope.from_data/1`
gives for it where that answers `{:ok, ...}`, and as the case states it
otherwise. `operation` is `present`, `submit` or `back`, handed over as
that operation, and any other value is handed over as itself, which is an
operation outside the three. `access` names one of the three test access
modules below, and any other value is handed over as itself, which is not
a module exporting `member?/2`. Every runtime supplies the three:

| Name | `member?(actor, scope)` | `scopes(actor)` | `allowed?(actor, scope, operation)` |
|---|---|---|---|
| `members` | `true` when `actor` is a list holding `Scope.to_data(scope)`, `false` otherwise | the items of `actor` that `Scope.from_data/1` admits, as `Scope` structs, in order; `[]` when `actor` is not a list | not exported |
| `present_only` | as `members` | as `members` | `true` when `operation` is `:present`, `false` otherwise |
| `not_boolean` | the string `"true"`, for every actor and scope | `[]` | not exported |

A refusal in the other two is stated as `{"error": reason}`, as Decision 5
states one. Progress is held in the
existing `journey.present` capability and its one case file,
`corpus/journey/present.json`, because it is a screen option `present/3`
reads.

### Typespecs

A contract for the code half, as the record's own typespecs are.

```elixir
# Riddler.Journey.Scope
@type t :: %Riddler.Journey.Scope{kind: String.t(), id: String.t()}

@spec new(term(), term()) :: {:ok, t()} | {:error, :invalid_scope}
@spec to_data(t()) :: %{required(String.t()) => String.t()}
@spec from_data(term()) :: {:ok, t()} | {:error, :invalid_scope}

# Riddler.Journey.Access
@type actor :: term()
@type operation :: :present | :submit | :back

@callback member?(actor(), Riddler.Journey.Scope.t()) :: boolean()
@callback scopes(actor()) :: [Riddler.Journey.Scope.t()]
@callback allowed?(actor(), Riddler.Journey.Scope.t(), operation()) :: boolean()
@optional_callbacks allowed?: 3

@spec check(term(), actor(), term(), term()) :: :ok | {:error, :no_such_journey}
@spec check_kind(term(), term()) :: :ok | {:error, :wrong_scope_kind}

# Riddler.Journey.Host
@type journey :: String.t()

@callback start(path :: String.t(), Riddler.Journey.Scope.t()) ::
            {:ok, journey(), Riddler.Journey.answer()} | {:error, :no_such_journey}
@callback present(journey()) ::
            {:ok, Riddler.Journey.Scope.t(), Riddler.Journey.answer()}
            | {:error, :no_such_journey}
@callback submit(journey(), Riddler.Journey.submit()) ::
            {:ok, Riddler.Journey.answer()}
            | {:error, [Riddler.Finding.t()]}
            | {:error, :no_such_journey}
@callback back(journey(), Riddler.Journey.back_request()) ::
            {:ok, Riddler.Journey.answer()}
            | {:error, [Riddler.Finding.t()]}
            | {:error, :no_such_journey}

# Riddler.Journey
@typedoc """
Optionally "back" => boolean() and "progress" => %{"step" => pos_integer(),
"of" => pos_integer()}. Other keys are not read.
"""
@type screen_opts :: map()
```

`check/4`'s access module, scope and operation, and `check_kind/2`'s two
arguments, are typed `term()` because a value outside the types is
answered with the refusal rather than left outside the function. `present/3`, `put_context/2`,
`decode_submit/1` and their specs are as the record and its Amendments give
them.

### Worked examples

**Patron registration, a returning patron.** The library's host scopes each
registration Journey to the patron it is for. A patron signed in as
`P-1001` resumes their own Journey; the host's access module,
`Library.PatronAccess`, answers `member?/2` from the patron's own id.
`ada` and `grace` below are the host's own values for two signed-in
patrons, `ada` being `P-1001`:

```elixir
{:ok, scope} = Riddler.Journey.Scope.new("patron", "P-1001")

Riddler.Journey.Scope.to_data(scope)
#=> %{"kind" => "patron", "id" => "P-1001"}

Riddler.Journey.Access.check(Library.PatronAccess, ada, scope, :present)
#=> :ok
```

Another patron opens the same Journey's link and is answered as if there
were no Journey there:

```elixir
Riddler.Journey.Access.check(Library.PatronAccess, grace, scope, :present)
#=> {:error, :no_such_journey}
```

The registration Path's record on the host says it takes the kind
`"patron"`, so the host checks the scope before it starts a Journey:

```elixir
Riddler.Journey.Access.check_kind(scope, "patron")
#=> :ok

{:ok, branch} = Riddler.Journey.Scope.new("branch", "B-12")
Riddler.Journey.Access.check_kind(branch, "patron")
#=> {:error, :wrong_scope_kind}

Riddler.Journey.Scope.new("patron", "")
#=> {:error, :invalid_scope}
```

**Patron registration, with progress.** The host's engine knows the
details screen is the first of three, and says so:

```elixir
Riddler.Journey.present(
  document,
  {:screen, "patron_details", %{"progress" => %{"step" => 1, "of" => 3}}},
  root
)
#=> {:ok,
#    %{
#      "state" => "screen",
#      "screen" => ...,
#      "moves" => %{"outcomes" => ["details_submitted"], "back" => false},
#      "progress" => %{"step" => 1, "of" => 3}
#    }}

Riddler.Journey.present(
  document,
  {:screen, "patron_details", %{"progress" => %{"step" => 4, "of" => 3}}},
  root
)
#=> {:error, :unknown_status}
```

The same call with no `"progress"` answers what riddler 0.6.0 answers for
it.

**The branch-library onboarding.** A branch library joins the network
through one Path: a screen asks which integrations the branch needs, and
the setup of each one it picked - a card reader, a catalogue sync, a
reading-list import - runs as a Path of its own. A librarian at branch
`B-12` works through it under the scope `{"branch", "B-12"}`, and the
host's access module answers `member?/2` from where the librarian works.
The setups' screens are under the same scope: the host supplies
`{"branch", "B-12"}` on every call for each of them, as it does for the
onboarding's own screens.

```elixir
{:ok, scope} = Riddler.Journey.Scope.new("branch", "B-12")

Riddler.Journey.Access.check(Library.StaffAccess, librarian, scope, :submit)
#=> :ok
```

The host's access module also implements `allowed?/3`, so that a volunteer
who belongs to the branch may look at the card reader setup but not
submit it:

```elixir
Riddler.Journey.Access.check(Library.StaffAccess, volunteer, scope, :present)
#=> :ok

Riddler.Journey.Access.check(Library.StaffAccess, volunteer, scope, :submit)
#=> {:error, :no_such_journey}
```

A setup step the branch may leave for later carries an authored button
raising `setup_deferred` with `validates` false; the host's engine decides
what that outcome does.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the
rule stated above answers a call one way, and this entry answers the same
call another". Decision 1 says "There is no behaviour for a host to
implement and no callback this package calls"; this entry adds two
behaviours, and `check/4` calls the host's `member?/2` and `allowed?/3`.
The Amendment of 2026-11-18 says a key the screen status's map carries
that its table does not name "is not read, and nothing of it reaches the
answer"; this entry reads `"progress"`, carries it onto the answer, and
refuses a malformed one. Decision 6 leaves identity undecided; this entry
decides it for an actor the host knows.

### What is unchanged

A host that implements neither behaviour and passes no `"progress"` key
sees every answer of riddler 0.6.0 unchanged, byte for byte: `present/3`
for every status, `put_context/2` and `decode_submit/1`, with their
refusals and findings. The screen document, its schema, `admit/1` and
`validate/1` are unchanged: no document carries a scope or a scope kind.
`Riddler.Finding` gains no field. `"moves"` is unchanged. Decision 6
stands for storage, the stepper and the transport: nothing here stores a
scope, steps a Journey, starts a process, keeps a session, renders or
transports. The runtime dependencies stay `predicator` and `solid`. The
vocabulary is the record's: `responses`, `context`, `outcome`, `writes`,
`nodes`, and a question owns its `answer_options`.

### What this decides of the open items

The Amendment of 2026-11-18 above leaves identity open under "What stays
open", as "which visitor, which execution, how a client names the Journey
it resumes"; that paragraph is not reworded. For an actor the host knows,
it is decided here: the host's access module says which actor belongs to
which scope, the Journey is named by the host's own string, and a renderer
resumes it through `Host.present/1`. Identity stays open only for the
anonymous visitor: one the host does not know, with no actor to pass.

### What this does not decide

- The anonymous visitor: how a Journey started by someone the host does not
  know is resumed, and by whom.
- Streaming.
- The transport: how a renderer reaches a host that is not in the same
  application, and how a refusal or a finding crosses it.
- A scope that changes after the Journey starts, and a Journey under more
  than one scope.
- How a storage package keeps the scope, for an execution and for one it
  starts from another.
- What a renderer shows for the refusal, and how it draws progress.

---

Noted 2026-11-23. The amendment above headed "who may see and step a
Journey, its scope, and the progress a host supplies" moves from `proposed`
to `accepted`, its Status line flipped in place and nothing else in it
reworded. The record's own Status stays accepted, and its row in
`docs/adr/README.md` is unchanged. The flip was decided by the conductor
under a standing consent, 2026-11-23.

It shipped in riddler 0.7.0, the commit tagged `v0.7.0` (`139349d`) and
published on Hex; its code half is `36f2b7b` (the scope), `0ff7b96` (the
access behaviour, its check, the kind check and the three test access
modules), `d50b404` (the host behaviour) and `e315060` (progress). It was
re-verified at the tag, every cite re-located by anchor there; `main` is
that commit. What was read:

- `Riddler.Journey.Scope.new/2`, `to_data/1` and `from_data/1` answer each
  row of the amendment's table as written: a kind and an id that are both
  strings of at least one byte give the struct, anything else
  `{:error, :invalid_scope}`; `from_data/1` reads only `"kind"` and `"id"`
  of a map and refuses a struct. The module has no function that changes a
  scope.
- `Riddler.Journey.Access` declares `member?/2`, `scopes/1` and, under
  `@optional_callbacks`, `allowed?/3`. `check/4` answers `:ok` or
  `{:error, :no_such_journey}` by the amendment's table: it calls
  `Code.ensure_loaded/1` on an atom `access` before it reads what the
  module exports, refuses a value that is not an atom without loading it,
  calls `allowed?/3` only after `member?/2` answers `true`, reads only an
  answer of exactly `true` as a yes, and rescues nothing. `check_kind/2`
  answers `:ok` only for a `Scope` whose `kind` equals a string of at least
  one byte, and calls nothing. Neither reads a store or starts a process.
- `Riddler.Journey.Host` declares `start/2`, `present/1`, `submit/2` and
  `back/2` with the amendment's typespecs, and its moduledoc carries "What
  a renderer asks, and when" as the amendment states it. Nothing in this
  package calls the four callbacks.
- `Riddler.Journey.present/3` reads `"progress"` from a screen status's map
  through the private `progress/1` in `lib/riddler/journey.ex`: a plain map
  whose `"step"` and `"of"` are integers of at least 1, `"step"` not above
  `"of"`, is carried at the answer root as those two keys alone; an absent
  one adds no key; anything else answers `{:error, :unknown_status}`. A
  status with no `"progress"` answers what it answered at `v0.6.0`, and
  `put_context/2` and `decode_submit/1` are unchanged since then. The
  presented answer's schema declares an optional `"progress"` object under
  its screen branch, `"step"` and `"of"` integers of at least 1. The screen
  document's schema, the submit's schema, `Riddler.Finding` and
  `Riddler.Screens` are unchanged since `ba33a99`, and the only change to
  `mix.exs` is `@version`.
- `priv/schemas/corpus-case.schema.json` enumerates `journey.from_data`,
  `journey.check` and `journey.check_kind`, and its descriptions of
  `capability` and of a case's input say what each exercises and takes.
  Each has its one case file under `corpus/journey/`, and the progress cases
  are in `corpus/journey/present.json`. `Riddler.Corpus` hands a
  `journey.check` case's `access` over as the test access module it names,
  its `scope` through `Scope.from_data/1` where that reads it, and its
  `operation` as the atom it names, each other value as itself.
- Every worked example was run at `139349d` with access modules written to
  the examples' description, and answers as written.

Three sentences are read, not changed:

- **The `members` test access module's `scopes` column.** The amendment's
  table says `scopes(actor)` of `members` gives "the items of `actor` that
  `Scope.from_data/1` admits". `Riddler.Corpus.TestAccess.Members.scopes/1`
  at `0ff7b96`, in `lib/riddler/corpus/test_access.ex`, lists only an item
  that is a scope's data form exactly, so an item `Scope.from_data/1`
  admits that carries a key beside `"kind"` and `"id"` is not listed. That
  is the amendment's own rule that a scope is in `scopes(actor)` exactly
  when `member?(actor, scope)` is `true`, which the `member?` column, an
  exact match on the data form, already met. No corpus answer reads it:
  `check/4` does not call `scopes/1`.
- **What is described and not cited.** The amendment says nothing it adds is
  "citable from `lib/`, `priv/` or `corpus/` until they land". All of it has
  landed, at the commits above, and the cites in this note are to them.
- **Its own status.** The amendment's opening paragraph calls its own part
  "written 2026-11-23 at `proposed`". It was written so; it now reads
  accepted, by this note.

This note decides nothing.

---

## Amendment, 2026-11-24: a presented screen carries `elements`, and a finding `element_key`

Status: accepted (2026-11-26, riddler 0.8.0)

Recorded 2026-11-24, bead rd-jezd, the companion of ADR-0002's amendment of
the same date headed "the children of a screen are `elements`, as
`schema_version` 2", which decides the document, admission, resolution and
the finding's field; this entry decides what of that crosses the wire. That
the children of a screen are renamed from `nodes` to `elements`, with a
version 1 document still admitted, was ruled by the operator, 2026-11-24,
and so was `element_key` on every finding. That the presented answer spells
`elements` for a document of either version was decided by the conductor
under a standing consent, 2026-11-24. The rest - the answer's keys, the
finding's wire form, the schemas and what a client changes - is this entry's
own, written 2026-11-24 at `proposed`.

Every cite below of the package as it stands is read at `59f58db`. The code
half is separate requests; nothing below is citable from `lib/`, `priv/` or
`corpus/` until they land, so what they add is described here, not cited.

### What the record now decides

**A presented screen's children are `"elements"`, for a document of either
version.** Decision 3 says `"screen"` holds `"key"`, `"title"` and `"nodes"`
as resolution leaves them; the key is `"elements"`. `present/3` answers the
screen `Riddler.Screens.resolve_screen/3` answers, in its data form (the
private `screen_data/2` in `lib/riddler/journey.ex` at `59f58db`), and
ADR-0002's amendment of this date decides that a resolved screen spells
`elements` whichever version its document is written in. So for the same
screen and root, a host presenting a version 1 document and one presenting its
version 2 form hand a client the same answer. The answer carries no
`schema_version` and gains none: a client reads one spelling and never needs
to know which version the host's document is. No presented answer carries
`"nodes"`.

**`"moves"` reads the presented elements.** The amendment above of
2026-11-18 says `"outcomes"` is the `outcome` of each button among the
presented screen's `"nodes"`; it is each button among its `"elements"`, in
document order, by the same rule. `"moves"` is otherwise unchanged.

**A finding's wire form carries `"element_key"`.** The wire form the
amendment above of 2026-11-18 tabulates under "A finding's wire form is its
struct's data form" has `"element_key"` where it has `"node_key"`: a string,
or `null`, the same value by the same rule. Every key of the form is present,
the six of the struct (`defstruct` in `lib/riddler/finding.ex` at `59f58db`
with its field renamed): `"code"`, `"message"`, `"field"`, `"element_key"`,
`"position"` and `"author_message"`. No finding carries `"node_key"`. A submit
finding's `"element_key"` and `"position"` are `null`, as its `node_key` and
`position` are today. The corpus compares a finding by `"code"`, `"field"` and
`"element_key"`.

**The schemas change with the release that makes the change.** In
`presented-answer.schema.json` the definition `node` is named `element`, and a
screen names and requires `"elements"` where it names and requires `"nodes"`
(its `screen` definition's `required` at `59f58db`). In `finding.schema.json`
`element_key` is named and required where `node_key` is. The amendment above
of 2026-11-18 says, under "No schema forbids a key it does not name", that
"An answer, a submit or a finding that carries a key a later release adds
still validates against an earlier release's schema", and the presented
answer schema's own `description` at `59f58db` says "what a later release
presents still validates against this one". Both hold for a key a release
adds, and this release removes two keys that earlier schemas require. An
answer of this release does not validate against the presented answer's
schema of riddler 0.7.0, and a finding does not validate against its finding
schema. The schemas are versioned with the package, as that amendment
decides, and the release's changelog names the change. No schema forbids a
key it does not name still: an earlier schema lets `"elements"` and
`"element_key"` through, and what it refuses is the `"nodes"` and
`"node_key"` it requires and no longer finds. The code half rewrites the
presented answer schema's `description` to match. Its sentence on what a
later release presents is said of a key a release adds, not of this
release's rename, and its node wording ("hidden nodes absent", "A node whose
type ...") says element, as do the descriptions of the definition it
renames.

**The enumeration and the fallback are said of elements.** The presented
answer's schema enumerates the element types, the same types as today, and a
client that meets an element whose `type` is not in the enumeration of the
schema it was built against does not render that element and does not let the
visitor submit that screen from it, as the amendment above of 2026-11-18
decides of a node.

### What a client or a host on riddler 0.7.0 changes

- It reads a presented screen's `"elements"` where it read `"nodes"`. Each
  element is what a node was: the same `"type"`, `"key"` and fields.
- It reads a finding's `"element_key"` where it read `"node_key"`, on a
  `document.*`, `response.*` or `submit.*` finding alike.
- It validates an answer and a finding against the schemas of the release it
  is built to.
- It sends the same submit: `"screen"`, `"outcome"` and `"responses"`, a
  response keyed by its question's key. `decode_submit/1` is unchanged but for
  the finding field's name.
- Its documents are ADR-0002's amendment of this date's to answer: a version 1
  document is presented as above, with no change to it.

### Typespecs

The record's `screen` typedoc, as its Typespecs give it, reads:

```elixir
@typedoc """
"key", "title", "elements" (the resolved elements, string-keyed) and
"diagnostics" => %{"missing_variables" => [...],
"undecidable_conditions" => [...]}.
"""
@type screen :: %{required(String.t()) => term()}
```

Every other type in the record and its amendments is unchanged.
`Riddler.Finding.t()` is ADR-0002's amendment of this date's.

### Worked examples

Patron registration, the document of the record's own worked examples. It is
a version 1 document, written with `"nodes"`, and it is admitted as it is. The
root is the returning visitor's, `%{"context" => %{"returning" => "yes",
"first_name" => "Ada"}}`:

```elixir
Riddler.Journey.present(document, {:screen, "patron_details"}, root)
#=> {:ok,
#    %{
#      "state" => "screen",
#      "screen" => %{
#        "key" => "patron_details",
#        "title" => "Get your library card",
#        "elements" => [
#          %{"type" => "text", "key" => "welcome_back",
#            "text" => "Welcome back, Ada."},
#          %{"type" => "text_question", "key" => "reminder_email",
#            "label" => "Email for due-date reminders",
#            "required" => true, "format" => "email"},
#          %{"type" => "button", "key" => "details_next",
#            "label" => "Continue", "outcome" => "details_submitted"}
#        ],
#        "diagnostics" => %{
#          "missing_variables" => [],
#          "undecidable_conditions" => []
#        }
#      },
#      "moves" => %{"outcomes" => ["details_submitted"], "back" => false}
#    }}
```

The same document at version 2, its `"nodes"` spelled `"elements"` and its
`"schema_version"` `2`, presents exactly this answer.

The visitor submits `"ada-at-example"` for the reminder email, and the host's
`validate_screen/3` refuses it. The finding the host sends the client is, on
the wire:

```json
{
  "code": "response.format",
  "message": "...",
  "field": "format",
  "element_key": "reminder_email",
  "position": null,
  "author_message": null
}
```

A submit with no `"outcome"` is refused by `decode_submit/1` with
`%Riddler.Finding{code: "submit.missing_field", field: "outcome",
element_key: nil, ...}`.

### Which sentences this supersedes

By the rule of ADR-0002's amendment of this date: from this entry on, wherever
this record, its amendments and its notes say node, nodes, `"nodes"` or
`node_key` of a child of a screen, read element, elements, `"elements"` and
`element_key`. Nothing above is edited, and the dated amendments and notes stay
as written. The rule governs, not a list, and it reaches every such passage.
Among the passages it reaches are Decision 3's paragraph headed
"The screen is data, and its diagnostics come with it."; the Typespecs'
`screen` typedoc; the worked examples' presented screens; and, in the
amendment of 2026-11-18, the `"moves"` paragraph's "among the presented
screen's `"nodes"`", the paragraph "A finding's wire form is its struct's data
form." with its table and its sentence on the corpus, "A submit finding's
`node_key` and `position` are nil", "The presented answer's schema enumerates
the node types." and "The fallback for a node type a client does not know."; in
the amendment of 2026-11-19, the worked example's `node_key: "details_next"`;
and the vocabulary the amendments of 2026-11-18 and 2026-11-23 list under
"What is unchanged", `nodes` among it. A worked example's document written
with `"nodes"` is a version 1 document, and stays one.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". Decision 3 answers a presented screen's children as `"nodes"`, and
this entry answers `"elements"`; the amendment of 2026-11-18 gives a finding's
wire form a `"node_key"`, and this entry gives it `"element_key"`; and that
amendment's reading that a later answer validates against an earlier schema is
answered another way for this release.

### What is unchanged

The status shapes and their refusals, the answer's `"state"`, `"moves"`,
`"reason"`, `"retry_after_ms"`, `"result"` and `"progress"`, the submit and
`decode_submit/1`'s codes and order, `put_context/2`, the access and host
behaviours and the scope are unchanged. A finding keeps its code, its message,
its `"field"`, its `"position"` and its `"author_message"`. `Riddler.Journey`
gains no function and no argument. Decision 6 stands: this package renders,
stores and transports nothing. The vocabulary is the record's: `responses`,
`context`, `outcome`, `writes`, `elements`, `element_key`, and a question owns
its `answer_options`.

### What this does not decide

- How a renderer draws an element, and the attributes it marks one with.
- The transport, identity for the anonymous visitor and streaming, as the
  amendments above leave them.
- When version 1 admission ends; ADR-0002's amendment of this date says what
  is ruled of it.

---

## Amendment, 2026-11-24: a presented screen carries `image`, `divider` and `link`, the new formats and hints, and an accessible label

Status: accepted (2026-11-26, riddler 0.9.0)

Recorded 2026-11-24, bead rd-6sdv, the companion of ADR-0002's amendment of
the same date headed "`image`, `divider` and `link`, the URL rule, the date
and time formats, the hints and an accessible label", which decides the
document, admission, resolution and the URL rule; this entry decides what of
that crosses the wire. The additions themselves, the URL rule and the bound
on a `data:` image were ruled by the operator, 2026-11-24, as that amendment
records. The rest - the enumeration, the schema's properties and what a
client built to an earlier release meets - is this entry's own, written
2026-11-24 at `proposed`.

Every cite below of the package as it stands is read at `d2e2d94`. The code
half is separate requests; nothing below is citable from `lib/`, `priv/` or
`corpus/` until they land, so what they add is described here, not cited.

### What the record now decides

**The presented screen carries the new types in the data form.** `"screen"`
holds what `Riddler.Screens.resolve_screen/3` answers, in its data form, as
Decision 3 says, so an `image`, a `divider` and a `link` that resolution
leaves on a screen are among its `"elements"`, with the fields ADR-0002's
amendment of this date tabulates under "What resolution answers": an image's
`"src"`, `"alt"`, `"size"` and `"fit"`; a link's `"label"`, `"href"` and
`"style"`; a divider's `"type"` and `"key"` alone. A `"src"` or `"href"` is
always a URL by that amendment's rule, never a path: `https:`, host-relative,
or, for an image's `"src"` written as a literal, a `data:` image of the four
media types within its bound. No presented answer carries another scheme. An
image or a link whose path reached no admitted URL is absent, and the screen's
`"diagnostics"` carry its `"missing_variables"` entry, the path and not the
value. The diagnostics keep the two lists they have.

**`"moves"` lists no link.** The amendment above of 2026-11-18 says
`"outcomes"` is the `outcome` of each button among the presented elements; a
link is not a button and carries no `outcome`, so no link is ever among
`"outcomes"` (the private `outcomes/1` in `lib/riddler/journey.ex` at
`d2e2d94` reads buttons alone). A client sends no submit for a link, and
following one is the client's navigation, of which this package hears
nothing.

**The presented answer's schema enumerates the three types.** The amendment
above of 2026-11-18 decides that the schema lists the element types a
presented screen can carry, and that a type the registry gains joins the
enumeration in the release whose code presents it. `image`, `divider` and
`link` join it in the release that carries the code half, each held to its
fields in their resolved form: an image requires `"key"`, `"src"` and
`"alt"`, each a string; a link requires `"key"`, `"label"` and `"href"`, each
a string; a divider requires `"key"`. The hints are typed as strings, and
`"searchable"` as a boolean. Within the definitions it already carries
(`presented-answer.schema.json`'s `element` definition at `d2e2d94`):

| Element | What its definition gains |
|---|---|
| every enumerated type | `"accessible_label"` and `"accessible_description"`, each a string |
| `text` | `"style"`, a string |
| `text_question` | `"style"`, a string; `"step"`, a number; `"date"`, `"time"` and `"datetime"` in the enumeration of `"format"` |
| `choice_question` | `"searchable"`, a boolean; an option's `"description"`, a string |
| `image` | a definition: `"src"`, `"alt"`, `"size"` and `"fit"` |
| `divider` | a definition, of the shared fields alone |
| `link` | a definition: `"label"`, `"href"` and `"style"` |

The definition's `description`, which names the enumerated types, names the
three. `variant` stays outside the enumeration, as resolution replaces it.
Nothing is required that is not required at `d2e2d94` but in the three new
definitions.

**What a client built to an earlier release meets.** The amendment above of
2026-11-18 says that no schema forbids a key it does not name, so every key
this entry adds to an existing type validates against an earlier release's
schema. Two things do not:

- An `image`, a `divider` or a `link` is outside an earlier schema's
  enumeration. The answer still validates, as that amendment decides of a
  type outside the enumeration, and a client built to that schema follows the
  fallback it states: it does not render the element and does not let the
  visitor submit that screen from it.
- A `text_question` whose `"format"` is `"date"`, `"time"` or `"datetime"`
  carries a value outside an earlier schema's enumeration of `"format"`, and
  an answer carrying one does not validate against that schema.

The schemas are versioned with the package, as that amendment decides, and
the release's changelog names the change. A screen that uses none of the
additions is presented exactly as at `d2e2d94`, and validates against the
schemas of both releases.

### Typespecs

Unchanged. The record's `screen` typedoc already says the resolved elements
are string-keyed, and each element's fields are ADR-0002's amendment of this
date's.

### Worked examples

Patron registration, the screen of ADR-0002's amendment of this date, with
the root's `"context"` holding
`{"branch": {"name": "Riverside", "photo_url": "https://library.example/riverside.jpg"}}`.
`present(document, {:screen, "patron_details"}, root)` answers, abridged to
three of its elements:

```elixir
#=> {:ok,
#    %{
#      "state" => "screen",
#      "screen" => %{
#        "key" => "patron_details",
#        "title" => "Get your library card",
#        "elements" => [
#          %{"type" => "image", "key" => "branch_photo",
#            "src" => "https://library.example/riverside.jpg",
#            "alt" => "The front of the Riverside branch",
#            "size" => "medium"},
#          %{"type" => "divider", "key" => "details_rule"},
#          %{"type" => "link", "key" => "borrowing_rules",
#            "label" => "Read the borrowing rules",
#            "href" => "https://library.example/borrowing-rules",
#            "style" => "inline",
#            "accessible_label" => "Read the borrowing rules of Riverside"},
#          ...
#        ],
#        "diagnostics" => %{
#          "missing_variables" => [],
#          "undecidable_conditions" => []
#        }
#      },
#      "moves" => %{"outcomes" => ["details_submitted"], "back" => false}
#    }}
```

The link is not among `"outcomes"`; the one button is. Where the branch's
`"photo_url"` is an `http:` URL, the answer has no `branch_photo`, and its
`"missing_variables"` holds `%{"key" => "branch_photo", "variable" =>
"context.branch.photo_url"}`.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". The amendment above of 2026-11-18 enumerates the element types a
presented screen carries and the formats a presented `text_question` names,
and this entry answers each with more; and that amendment's reading that a
later answer validates against an earlier schema is answered another way for
an answer carrying a new format.

### What is unchanged

The status shapes and their refusals, the answer's `"state"`, `"reason"`,
`"retry_after_ms"`, `"result"` and `"progress"`, `"moves"` but for the
sentence on links, the submit and `decode_submit/1`, `put_context/2`, the
access and host behaviours, the scope and a finding's wire form are
unchanged. `Riddler.Journey` gains no function and no argument. Decision 6
stands: this package renders, stores and transports nothing. The vocabulary
is the record's: `responses`, `context`, `outcome`, `writes`, `elements`,
`element_key`, and a question owns its `answer_options`.

### What this does not decide

- How a renderer draws an image, a divider, a link or a hint, and the
  attributes it marks one with.
- Named sets of types a client advertises when a screen is presented, and
  what the server answers a client that does not support a type.
- The transport, identity for the anonymous visitor and streaming, as the
  amendments above leave them.

---

## Amendment, 2026-11-24: a presented screen's diagnostics may carry `undecidable_checks`

Status: accepted (2026-11-26, riddler 0.9.0)

Recorded 2026-11-24, bead rd-t1ap, the companion of ADR-0002's amendment of
the same date headed "a question's `checks`, conditions its author writes and
the host's validation evaluates", which decides the field, admission,
response validation and the diagnostics entry; this entry decides what of
that crosses the wire. That a question may carry checks its author writes as
predicator conditions, evaluated in the host like the rest of response
validation, was ruled by the operator, 2026-11-24, and so was that a check
whose condition cannot be decided raises no finding and is reported in the
diagnostics. The rest - the key on the wire, the schema's property, and what
a client built to an earlier release meets - is this entry's own, written
2026-11-24 at `proposed`.

Every cite below of the package as it stands is read at `3d5085f`. The code
half is a separate request; nothing below is citable from `lib/`, `priv/` or
`corpus/` until it lands, so what it adds is described here, not cited.

### What the record now decides

**A presented screen's `"diagnostics"` may carry a third list.** Decision 3
says the diagnostics carry `"missing_variables"` and
`"undecidable_conditions"`, and the amendment above of this date headed "a
presented screen carries `image`, `divider` and `link`, the new formats and
hints, and an accessible label" says they keep the two lists they have. This
entry answers that call another way. Where resolution reports a check the
root could not decide, `"diagnostics"` carries `"undecidable_checks"` beside
the two: a list in document order, each entry an object of `"key"`, the
question's key, `"code"`, the check's code, and `"condition"`, the check's
condition, each as the document wrote it. `"code"` and `"condition"` are
always strings: ADR-0002's amendment of this date has resolution skip, in a
document no one validated, a check entry that is not an object or whose
`condition`, `code` or `message` is not a string, so no such entry is
reported. Where resolution reports none, the
key is absent and the diagnostics are as at `3d5085f`, so a screen with no
check, or none undecided, is presented byte for byte as before. An entry
carries no response. It rides inside `"screen"`, as the diagnostics do, in
the data form of Decision 3.

**The presented answer's schema names it.** The `diagnostics` definition in
`presented-answer.schema.json` (at `3d5085f`) gains an optional property
`undecidable_checks`: an array of objects, each requiring `key`, `code` and
`condition`, each a string, described as a check the root could not decide,
whose question is shown and which raised no finding. Its `required` stays
the two lists. Because no schema forbids a key it does not name, as the
amendment above of 2026-11-18 decides, an answer carrying the key validates
against an earlier release's schema too, and a client built to that schema
meets an unknown key it may ignore.

**A presented question carries no `checks`.** ADR-0002's amendment of this
date leaves a resolved question without its `checks`, as without its
`condition`, so no element of a presented screen carries one and no element
definition in the schema gains a property. A client is not handed a check
as part of a question and evaluates none. An undecided check's `"code"` and
`"condition"` do reach the client, in the diagnostics entry above, as an
undecidable element condition's `"condition"` does in
`"undecidable_conditions"` at `3d5085f`.

**A check's finding is in the wire form a finding already has.** A failing
check's finding is a `Riddler.Finding` like any other: its `"code"` the
author's code, in the `check.` namespace; its `"field"` `"checks"`; its
`"element_key"` the question's key; its `"position"` `null`; its
`"author_message"` the check's message. `finding.schema.json` (at `3d5085f`)
enumerates no code and describes `"author_message"` as the text the
document's author set for the finding's code on the question its response
is about, which a check's message is; it does not change. A client tells an
author's finding from the package's by the `check.` prefix, and shows
`"author_message"` where it is a string, as for any finding.

### Typespecs

The record's `screen` typedoc, as the amendment above of this date headed "a
presented screen carries `elements`, and a finding `element_key`" gives it,
reads:

```elixir
@typedoc """
"key", "title", "elements" (the resolved elements, string-keyed) and
"diagnostics" => %{"missing_variables" => [...],
"undecidable_conditions" => [...]}, with "undecidable_checks" => [...]
beside them where resolution reported a check it could not decide.
"""
@type screen :: %{required(String.t()) => term()}
```

Every other type in the record and its amendments is unchanged.

### Worked examples

Patron registration, the screen `"patron_contact"` of ADR-0002's amendment of
this date. With a root whose `"context"` carries no `"today"` and no
`"branch"`, and whose `"responses"` carry `"birth_date": "2031-04-17"` and
`"holds_requested": "7"` and nothing else,
`present(document, {:screen, "patron_contact"}, root)` answers, abridged to
the diagnostics:

```elixir
#=> {:ok,
#    %{
#      "state" => "screen",
#      "screen" => %{
#        "key" => "patron_contact",
#        "title" => "How we reach you",
#        "elements" => [...],
#        "diagnostics" => %{
#          "missing_variables" => [],
#          "undecidable_conditions" => [],
#          "undecidable_checks" => [
#            %{"key" => "birth_date",
#              "code" => "check.birth_date_in_future",
#              "condition" => "trim(responses.birth_date)::date <= context.today::date"},
#            %{"key" => "holds_requested",
#              "code" => "check.too_many_holds",
#              "condition" => "responses.holds_requested::integer <= context.branch.max_holds"}
#          ]
#        }
#      },
#      "moves" => %{"outcomes" => ["contact_submitted"], "back" => false}
#    }}
```

The two email questions are nothing answered, so neither's check is read and
neither is listed. With the root's `"context"` carrying `"today"` and
`"branch"`, both checks are decided, and the diagnostics carry the two lists
alone.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". Decision 3 and the amendment above of this date answer which lists
a presented screen's diagnostics carry with two; this entry answers it with
a third where it holds an entry.

### What is unchanged

The status shapes and their refusals, the answer's `"state"`, `"reason"`,
`"retry_after_ms"`, `"result"` and `"progress"`, `"moves"`, the submit and
`decode_submit/1`, `put_context/2`, the access and host behaviours, the
scope, every element's presented fields, a finding's wire form and
`finding.schema.json` are unchanged. `Riddler.Journey` gains no function and
no argument. Decision 6 stands: this package renders, stores and transports
nothing, and it reads no clock. The vocabulary is the record's: `responses`,
`context`, `outcome`, `writes`, `elements`, `element_key`, and a question
owns its `answer_options`.

### What this does not decide

- How a client shows a check's finding beyond `"author_message"`, and
  whether it shows an undecided check to anyone.
- A check handed to a client or evaluated in one.
- The transport, identity for the anonymous visitor and streaming, as the
  amendments above leave them.

---

Noted 2026-11-26, bead rd-d8rq. Two notes by addition, read against `main` at
`fde4a57`, the commit tagged `v0.9.0`, and at `d2e2d94`, the commit tagged
`v0.8.0`.

**Decision 6, as the amendments of 2026-11-24 restate it.** The amendment
above headed "a presented screen carries `elements`, and a finding
`element_key`" says under "What is unchanged" that "Decision 6 stands: this
package renders, stores and transports nothing"; the amendment headed "a
presented screen carries `image`, `divider` and `link`, the new formats and
hints, and an accessible label" says the same, and the amendment headed "a
presented screen's diagnostics may carry `undecidable_checks`" says it with
"and it reads no clock". Decision 6 lists what this package does not own by
its own list: storage, the stepper, the transport and identity. That it
renders nothing is not Decision 6's but the amendment above of 2026-11-18's,
in its paragraph "The fallback for a node type a client does not know." ("This
package renders nothing and sees no client"). Read each sentence as Decision
6's list standing, with the rendering half cited to that amendment. "It reads
no clock" is about the package's own code, as ADR-0002's amendment of
2026-11-24 headed "a question's `checks`, conditions its author writes and
the host's validation evaluates" says ("This package reads no clock of its
own"); whether a condition may read the evaluator's clock is left by that
amendment under "What this does not decide". At both commits nothing under
`lib/` renders, keeps a store, starts a process, calls a transport or reads
the system clock.

**Two counts, read without them.** The elements amendment says a finding's
wire form carries every key, "the six of the struct", and then lists them;
and that "this release removes two keys that earlier schemas require", which
the same paragraph names as `"nodes"` and `"node_key"`. Read each sentence
without its count: the keys are the ones listed after the first, and the two
named in the second's paragraph. Each list matches `main` at both commits:
the struct's fields are `:code`, `:message`, `:field`, `:element_key`,
`:position` and `:author_message`, and riddler 0.7.0's presented answer and
finding schemas require `"nodes"` and `"node_key"`.

Nothing above is changed, and this note decides nothing.

---

Noted 2026-11-26. The three amendments above headed "a presented screen
carries `elements`, and a finding `element_key`", "a presented screen carries
`image`, `divider` and `link`, the new formats and hints, and an accessible
label" and "a presented screen's diagnostics may carry `undecidable_checks`"
move from `proposed` to `accepted`, each Status line flipped in place and
nothing else in them reworded. The record's own Status stays accepted, and
its row in `docs/adr/README.md` is unchanged. The flip was decided by the
conductor under a standing consent, 2026-11-26.

**A presented screen carries `elements`, and a finding `element_key`.** It
shipped in riddler 0.8.0, the commit tagged `v0.8.0` (`d2e2d94`) and
published on Hex; its code half is `69921a2` (the wire spelled `elements` and
`element_key`, and the schemas) and `3d50442` (the presented schema's
sentence on a later key scoped). It was re-verified at the tag and again at
`fde4a57`. What was read:

- `Riddler.Journey.present/3` answers the worked example as written for the
  version 1 document and the same answer for its version 2 form, `"moves"`
  listing the one button's outcome; it carries no `"nodes"` and no
  `schema_version`.
- A finding's data form carries the six keys, `"element_key"` among them and
  no `"node_key"`; `decode_submit/1` refuses a submit with no `"outcome"` by
  `submit.missing_field`, its `element_key` `nil`.
- `presented-answer.schema.json` names its definition `element`, and its
  `screen` requires `"elements"`; `finding.schema.json` requires
  `element_key`; the answer and the finding validate against both. The
  presented schema's description says "hidden elements absent" and scopes its
  later-release sentence to "a key a later release adds".
- Decision 6's sentence and the two counts are read as the note of this date
  above says.

**A presented screen carries `image`, `divider` and `link`, the new formats
and hints, and an accessible label.** It shipped in riddler 0.9.0, the
commit tagged `v0.9.0` (`fde4a57`) and published on Hex; its code half is
the commits ADR-0002's flip note of this date names for its companion. It
was re-verified at the tag. What was read:

- The worked example presents the three elements as written, the link not
  among `"outcomes"`; with an `http:` photo URL the image is absent and
  `"missing_variables"` carries the path.
- `presented-answer.schema.json`'s `element` definition enumerates the three
  types, holds each to the fields and requirements the table gives, types
  `"step"` a number, `"searchable"` a boolean and an option's
  `"description"` a string, enumerates `"date"`, `"time"` and `"datetime"`
  for `"format"`, and gives every enumerated type the two accessible fields;
  no `required` it held at `d2e2d94` changed, and the only new ones are the
  three definitions' and the `undecidable_checks` entry's below.
- The worked answer validates against this release's schema. Against
  riddler 0.8.0's it fails only for the `date` question; with that question
  taken out it validates, and a screen using none of the additions validates
  against both.

**A presented screen's diagnostics may carry `undecidable_checks`.** It
shipped in riddler 0.9.0 (`fde4a57`); its code half is `80c98cd`. It was
re-verified at the tag. What was read:

- The worked example presents `"undecidable_checks"` with the two entries as
  written, in document order; with `"today"` and `"branch"` in the context
  the diagnostics carry the two lists alone; no presented element carries
  `"checks"`.
- The schema's `diagnostics` definition gains an optional
  `undecidable_checks`, its items requiring `key`, `code` and `condition`,
  each a string; its `required` stays the two lists. `finding.schema.json`
  is unchanged since `3d5085f`. The `Riddler.Journey` `screen` typedoc and
  `present/3`'s documentation name the third list.

One sentence of each is read, not changed: each amendment's opening paragraph
calls its own part written "at `proposed`", and says nothing it adds is
citable until the code lands. Each was written so; the code has landed at the
commits above, and each now reads accepted, by this note.

The notes above that read any of the three stand under the acceptance.

---

Noted 2026-12-01, bead rd-rimy. Four readings of the amendment headed "who
may see and step a Journey, its scope, and the progress a host supplies",
read against `main` at `ec4af52`. Nothing above is reworded, and this note
decides nothing.

- **Who decided the start check.** The amendment's opening paragraph names
  what was ruled and what is its own, and neither list names the check a
  renderer asks before a start (the first bullet of "What a renderer asks,
  and when"). That check was added in the first cure of the request that
  recorded the amendment, and the operator ruled it, 2026-11-23: a renderer
  asks `check/4` with `:present` and the scope the Journey is to be started
  under, before `start/2` is called. The opening paragraph's "on mount, on
  every submit and on every back" names the other three asks and is read as
  not exhaustive of the contract; the contract is the bullet list.
- **The `members` columns agree.** The table row for `members` says its
  `scopes(actor)` gives "the items of `actor` that `Scope.from_data/1`
  admits", and its `member?` column is an exact match on the data form.
  `Riddler.Corpus.TestAccess.Members.scopes/1` in
  `lib/riddler/corpus/test_access.ex` lists an item only when
  `Scope.to_data/1` of what `Scope.from_data/1` read equals the item, so an
  item with a key beside `"kind"` and `"id"` is not listed, and
  `member?/2` answers `false` for it. The two columns agree: a scope is in
  `scopes(actor)` exactly when `member?(actor, scope)` is `true`. That has
  been so since `0ff7b96`, where the module was added, and is unchanged at
  `ec4af52`; the table row's wording is read as that exact form.
- **The inputs and ok answers of two capabilities.** Read from
  `priv/schemas/corpus-case.schema.json` at `ec4af52`, and from the runner
  clauses of `Riddler.Corpus` for `journey.from_data` and
  `journey.check_kind`. `journey.from_data` takes the one input key `data`,
  any JSON value, and answers `{"ok": true, "scope": {"kind": ..., "id":
  ...}}`, the scope's data form, or `{"error": reason}` with the reason
  `invalid_scope`. `journey.check_kind` takes `scope`, handed over as
  `journey.check` hands it over, and `expected_kind`, any JSON value, and
  answers `{"ok": true}` or `{"error": "wrong_scope_kind"}`. `journey.check`
  takes `access`, `actor`, `scope` and `operation`, as the amendment stated.
- **One long line is left.** A line of the amendment's closing typing
  sentence runs past the file's width. Re-wrapping a merged record in place
  is allowed only as a formatting-only change, labelled so, whose
  word-level diff shows no changed word; it is not made inside a note, which
  adds lines and removes none, so the line is left.

---

## Amendment, 2026-12-01: a presented screen's elements are a tree

Status: accepted (2026-12-02, riddler 0.10.0)

Recorded 2026-12-01, bead rd-pnvr, the companion of ADR-0002's amendment of
the same date headed "`group` and `row`, containers that survive
resolution", which decides the two types, admission, the admit constraints
and resolution; this entry decides what of that crosses the wire. That the
layout vocabulary is `group` and `row`, a card being a style of `group`, and
that `align`, `justify` and `weight` are closed sets a renderer may ignore,
were ruled by the operator, 2026-11-24. The rest - the presented shape of a
container, the order of `"outcomes"`, and what a version 1 document presents
- is this entry's own, written 2026-12-01 at `proposed`.

Every cite below of the package as it stands is read at `5b74d3a`. The code
half is a separate request; nothing below is citable from `lib/`, `priv/` or
`corpus/` until it lands, so what it adds is described here, not cited.

### What the record now decides

**A presented screen's `"elements"` are a tree.** Decision 3 says
`"screen"` holds the screen `resolve_screen/3` answers, in its data form,
"each container collapsed to its winner". From this entry a shown `group`
or `row` is not collapsed: it is an element of the presented screen, in the
place the document wrote it, carrying its own `"elements"`, the shown
children ADR-0002's amendment of this date resolves, each in the same data
form, to any depth that amendment admits. A presented group carries
`"type"`, `"key"` and `"elements"`, with `"title"`, rendered, and `"style"`,
as written, where the document wrote them; a presented row carries
`"type"`, `"key"` and `"elements"`, with `"align"` and `"justify"`, as
written, where the document wrote them; a row's child carries `"weight"`,
as written, where the document wrote one. Each may carry the two accessible
fields any element carries. No presented container carries `"condition"`,
and none is empty: a container with no shown child is absent, as that
amendment decides. A `variant` is still replaced by its winner wherever it
sits, so the only elements of a presented screen that carry `"elements"` are
groups and rows.

**`"moves"` lists the shown buttons depth-first, in document order.** The
amendment above of 2026-11-24 headed "a presented screen carries
`elements`, and a finding `element_key`" says `"outcomes"` is the `outcome`
of each button among the presented screen's `"elements"`, in document order.
With a tree, "among" reaches every shown button at any depth, and the order
is depth-first: a container's buttons are listed where the container stands,
before anything that follows it. A button is listed exactly when it is
shown, as before; a button under a hidden or absent container is not shown.
The private `outcomes/1` in `lib/riddler/journey.ex` at `5b74d3a` reads the
screen's own list, which is every shown button while the list is flat; the
code half walks the tree. `"back"` and the rest of `"moves"` are unchanged,
and a client still reads what it may submit from `"moves"` and never derives
it from the elements.

**A version 1 document cannot spell a container, so it presents a flat
list.** ADR-0002's amendment of this date makes `group` and `row` types of
version 2 only: in a document read as version 1 they are
`document.unknown_type`. So the answer `present/3` gives for a version 1
document is the answer it gave at `5b74d3a`, byte for byte, its elements a
flat list, `weight` or not: in version 1 `weight` is a field that version
does not know, dropped at admit as it is today. A version 2 document that
carries no group, no row and no `weight` presents a flat list too, byte for
byte as at `5b74d3a`; one that carries `weight` on an element that is not a
row's child is refused `document.weight_outside_row` by ADR-0002's
amendment of this date. Only a document that writes a group or a
row presents a tree.

**The submit and the findings are unchanged.** A submit is `"screen"`,
`"outcome"` and `"responses"`, a response keyed by its question's key
wherever the question sits; nothing in a submit names a container or a
position. A finding's wire form is unchanged; a finding about a container,
or about an element inside one, names it by `"element_key"` as any finding
does.

**The schema enumerates the two types in the release that presents them.**
The amendment above of 2026-11-18 decides that the presented answer's
schema lists the element types a presented screen can carry, and that a
type the registry gains joins the enumeration in the release whose code
presents it. `group` and `row` join it in the release that carries the code
half, each held to its presented fields: `"key"` and `"elements"` required,
`"elements"` a list of the schema's own elements; a group's `"title"` and
`"style"` strings; a row's `"align"` and `"justify"` each one of its set's
members. `"weight"` is typed a number above zero on any element of the
schema, which says it is presented on a row's child alone. No schema forbids
a key it does not name, as that amendment decides, so an answer that carries
no container validates against an earlier release's schema as it does today.

### Typespecs

The record's `screen` typedoc, as the amendment above of 2026-11-24 headed
"a presented screen's diagnostics may carry `undecidable_checks`" gives it,
reads:

```elixir
@typedoc """
"key", "title", "elements" (the resolved elements, string-keyed, a group or
a row carrying its own shown "elements") and "diagnostics" =>
%{"missing_variables" => [...], "undecidable_conditions" => [...]}, with
"undecidable_checks" => [...] beside them where resolution reported a check
it could not decide.
"""
@type screen :: %{required(String.t()) => term()}
```

Every other type in the record and its amendments is unchanged.

### Worked examples

Patron registration, the screen `"patron_name"` of ADR-0002's amendment of
this date. With a root whose `"context"` is `{"first_name": "Ada", "age":
34}`, `present(document, {:screen, "patron_name"}, root)` answers:

```elixir
#=> {:ok,
#    %{
#      "state" => "screen",
#      "screen" => %{
#        "key" => "patron_name",
#        "title" => "Your name",
#        "elements" => [
#          %{"type" => "group", "key" => "name_card",
#            "title" => "Name on your card, Ada", "style" => "card",
#            "elements" => [
#              %{"type" => "row", "key" => "name_row",
#                "align" => "start", "justify" => "space_between",
#                "elements" => [
#                  %{"type" => "text_question", "key" => "given_name",
#                    "label" => "Given name", "required" => true, "weight" => 1},
#                  %{"type" => "text_question", "key" => "family_name",
#                    "label" => "Family name", "required" => true, "weight" => 2}
#                ]}
#            ]},
#          %{"type" => "text", "key" => "adult_notice",
#            "text" => "Your card is ready the same day."},
#          %{"type" => "button", "key" => "name_next", "label" => "Continue",
#            "outcome" => "name_submitted"}
#        ],
#        "diagnostics" => %{"missing_variables" => [], "undecidable_conditions" => []}
#      },
#      "moves" => %{"outcomes" => ["name_submitted"], "back" => false}
#    }}
```

A visitor who fills both names submits `{"screen": "patron_name",
"outcome": "name_submitted", "responses": {"given_name": "Ada",
"family_name": "Lovelace"}}`, the same submit the two questions would take
if they sat on the screen's own list. Were `name_next` written inside
`name_card`, after `name_row`, `"outcomes"` would be the same, the button
reached depth-first inside the group.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". Decision 3 answers a presented screen with every container
collapsed to its winner, a flat list; this entry answers a screen that
writes a group or a row with a tree.

### What is unchanged

The status shapes and their refusals, the answer's `"state"`, `"reason"`,
`"retry_after_ms"`, `"result"` and `"progress"`, `"back"`, the submit and
`decode_submit/1`, `put_context/2`, the access and host behaviours, the
scope, the diagnostics' lists, every other element's presented fields, a
finding's wire form and `finding.schema.json` are unchanged.
`Riddler.Journey` gains no function and no argument. Decision 6 stands as
the note above of 2026-11-26 reads it. The vocabulary is the record's:
`responses`, `context`, `outcome`, `writes`, `elements`, `element_key`, and
a question owns its `answer_options`.

### What this does not decide

- What a client that does not know `group` or `row` is handed, how a client
  says which element types it knows, and whether a container may be
  replaced by its children for such a client; a later entry decides these.
  Until it lands, the fallback the amendment above of 2026-11-18 states for
  a type a client does not know holds for both.
- How a client draws a group, a row or a weight.
- The transport, identity for the anonymous visitor and streaming, as the
  amendments above leave them.

---

## Amendment, 2026-12-01: named type sets, the sets a client supports, and the answer fitted to them

Status: accepted (2026-12-02, riddler 0.10.0)

Recorded 2026-12-01, bead rd-kw4i, the companion of ADR-0002's amendment of
the same date headed "a host's own kinds, in a set the host writes and
passes", which decides what a host's kind is and where its set is passed;
this entry decides the sets, what a client says it supports, and what a
present answers for it. That the element types are named sets a client
advertises on every present, that a transparent container is flattened for
a client that does not know it, and that a type a client does not know is a
refusal the host can route, was ruled by the operator, 2026-11-24. That the
core's sets are `riddler.screens/<n>`, `riddler.screens/1` being the eleven
types riddler 0.9.0 shipped and `riddler.screens/2` adding `group` and
`row`, that a host's set is `<host>.<name>/<n>`, and that a client naming no
set means `riddler.screens/1`, was ruled by the operator, 2026-11-30. That a
titled group, flattened, has its title presented as a heading before its
children was ruled by the operator, 2026-11-30. That the refusal is "a
waiting answer with reason unsupported_elements and no retry, which every
transport already carries; the host's module may answer its own fallback
screen instead" was ruled by the operator, 2026-11-30. That
`Riddler.Journey.present/3` takes the sets in its options, that
`Riddler.Journey.Host` gains an optional `present/2`, and that a transport
calls it when the host exports it and otherwise calls `present/1` and fits
the answer itself, so that a host written for 0.9.0 keeps working, was ruled
by the operator, 2026-11-30. The rest - the spelling of the options, what a
set name the package does not know means, the heading's key and level, what
a flattened container drops, the shape of `present/2`'s options, and the
name and shape of the function a transport fits with - is this entry's own,
written 2026-12-01 at `proposed`.

Every cite below of the package as it stands is read at `8ccc751`. The code
half is a separate request; nothing below is citable from `lib/`, `priv/` or
`corpus/` until it lands, so what it adds is described here, not cited.

### What the record now decides

**A type set is a name and a fixed list of element types.** A set's name is
`<owner>.<name>/<n>`: `<owner>` and `<name>` each match
`[a-z][a-z0-9_]*`, and `<n>`, the set's own version, is an integer from 1.
The core's sets are owned by `riddler`, are named `riddler.screens/<n>`, and
are derived from the registry; no other owner is `riddler`. Each core name
names exactly the list below:

| Set | Its types |
|---|---|
| `riddler.screens/1` | `boolean_question`, `button`, `choice_question`, `divider`, `heading`, `image`, `link`, `secret_question`, `text`, `text_question` and `variant` |
| `riddler.screens/2` | the eleven of `riddler.screens/1`, and `group` and `row` |

The eleven are the module attribute `@types` in
`lib/riddler/screens/registry.ex` at `fde4a57`, the commit tagged `v0.9.0`.
`group` and `row` are the types ADR-0002's amendment of this date headed
"`group` and `row`, containers that survive resolution" adds to the
registry; at `8ccc751` its `@types` holds those eleven and `group` and
`row`. The package reads `riddler.screens/2` from the release that carries
that amendment's code half. A `variant` is in
`riddler.screens/1` and never matters to a client: resolution replaces it
with its winner or with nothing, so no presented screen carries one. A
host's set is named by the host, `<host>.<name>/<n>` with `<host>` not
`riddler` (the library's: `library.kinds/1`), and holds the host's own
kinds, as ADR-0002's companion amendment of this date decides.

**A client names the sets it supports on every present, and naming none is
naming `riddler.screens/1`.** A client lists every set it supports, the
core's and a host's alike. In `present/3` the sets arrive in a screen
status's options: `{:screen, key, opts}`, `opts` carrying `"supports"`, a
list of set names, each a string. `{:screen, key}`, an `opts` with no
`"supports"`, and a `"supports"` that is an empty list each name no set,
and are read as `["riddler.screens/1"]`. A name the package does not know -
a core number it has no list for, or a host's set the call was not passed -
holds no type: it is not refused, and it adds nothing. A `"supports"` that
is not a list of strings is `{:error, :unknown_status}`, as an `opts` whose
`"back"` is not a boolean is at `8ccc751` (the `present/3` doc). The host's
own sets arrive beside it under `"sets"`, a list of the set modules
ADR-0002's companion amendment describes, and a `"sets"` that is not a list
is `{:error, :unknown_status}` too. `:waiting`, `:done` and their forms take
no sets: their answers carry no screen.

**A present answers one of three.** For a screen status, `present/3`
resolves the screen as before and then fits it to the supported types, the
union of the types of every named set the package knows:

1. Every shown element, at any depth, has a supported type: the answer is
   the screen as is.
2. Otherwise every shown `group` and `row` whose type is not supported is
   replaced by its shown children, in order, as the next paragraph says.
   If every element then shown has a supported type, the answer is that
   flattened screen.
3. Otherwise a shown element whose type is not transparent is outside
   every named set, and the answer is `%{"state" => "waiting", "reason" =>
   "unsupported_elements"}`, with no `"retry_after_ms"`.

`group` and `row` are the only transparent types: each adds arrangement and
no meaning a visitor reads, so its children in order say what it said. No
other type is, a host's kind included, so an element of any other type that
the client's sets do not hold is the third answer, never replaced. Whether
an element is shown is resolution's, as before: an element a condition hid,
a candidate that did not win, or a container left absent is not shown and is
never weighed.

**A flattened group's title is a `heading` before its children.** A group
with a `"title"`, replaced, is replaced first by a heading and then by its
children. The heading carries `"type"` `"heading"`; the group's `"key"`,
which names nothing else once the group is gone, so every key stays unique;
`"level"`, the group's depth plus one, its depth counted as ADR-0002's
amendment of this date headed "`group` and `row`, containers that survive
resolution" counts it (the number of groups and rows it sits inside, plus
one), so 2 for a group on the screen's own list and at most 4, that
amendment admitting depth 3 at most; and `"text"`, the title as
rendered. Nothing else of a replaced container reaches the answer: a group's
`"style"`, a row's `"align"` and `"justify"`, its children's `"weight"` and
the container's accessible fields are dropped. An untitled group and a row
leave no element of their own. A container ADR-0002's amendment of this date
leaves absent, with no shown child, is absent here too, and its title with
it. The diagnostics are not changed by fitting: a missing variable in a
replaced group's title is reported as it was.

**`"moves"` is unchanged by fitting.** Flattening keeps the order of every
element it keeps, so the depth-first order of the amendment above of this
date headed "a presented screen's elements are a tree" is the order of the
flattened list, and `"outcomes"` lists the same outcomes in the same order.
`"back"` and `"progress"` are unchanged on a screen answer. The third answer
carries no `"screen"`, no `"moves"` and no `"progress"`: it is a waiting
answer, and carries what a waiting answer carries.

**The refusal is a waiting answer the host may route.** `unsupported_elements`
is a value of a waiting answer's `"reason"`, the first this package writes
itself. The presented answer's schema types `"reason"` as a string
(`priv/schemas/presented-answer.schema.json` at `8ccc751`), so no schema
changes. There is no `"retry_after_ms"`: asking again with the same sets
answers the same. A host that would show the visitor something else, its
own fallback screen, answers that in its place, through `present/2`.

**How the sets reach the host's module: an optional `present/2`.**
`Riddler.Journey.Host` gains `present/2`, an optional callback:
`present(journey, opts)`, where `opts` is a string-keyed map carrying
`"supports"`, the list of set names the client sent, and no `"supports"`
when the client named none. It answers what `present/1` answers,
`{:ok, scope, answer}` or `{:error, :no_such_journey}`, with `answer`
already fitted: a host passes `"supports"` on into its `{:screen, key,
opts}` status, with its own sets under `"sets"`, and may answer anything
`present/3` answers in place of the refusal. A transport calls `present/2`
when the host exports it and hands its answer on as the host answered it.
When the host does not export it, the transport calls `present/1`, as
before, and fits the answer itself with `Riddler.Journey.fit/2`. The four
callbacks `Riddler.Journey.Host` declares at `8ccc751`
(`lib/riddler/journey/host.ex`) are unchanged, so a host written for 0.9.0
compiles and answers as before, and its clients get flattening from the
transport.

**`Riddler.Journey.fit/2` fits an answer a transport holds.** `fit(answer,
opts)` takes a presented answer and the `opts` a transport would pass to
`present/2`, and answers `{:ok, answer}`, the answer fitted by the three
answers above over the core's sets alone: no host's set is passed to it, so
a name that is not a core set's holds no type there. It reads `"supports"`
and nothing else of `opts`. A waiting or done answer is answered as it is,
and so is a screen answer every type of which is supported, so fitting an
answer twice answers what fitting it once does. An `opts` whose
`"supports"` is not a list of strings is `{:error, :unknown_status}`, the
refusal `present/3` gives for it, so a transport handles one refusal. It is
pure, as every function of `Riddler.Journey` is, and reads no document. A
host whose documents carry its own kinds therefore exports `present/2`: a
transport's own fit knows only the core's sets.

**Every answer a client is handed is fitted to the sets it named.** That
holds of a transport's answer to a start, a submit and a back as of a
present. Which call a transport makes to fit the answer `start/2`,
`submit/2` and `back/2` return is the transport's, and is recorded in its
own package's record.

**A document of riddler 0.9.0's vocabulary, presented to a caller that
names no set, answers exactly as riddler 0.9.0 answered it.** Naming no set
is naming `riddler.screens/1`, which holds every type riddler 0.9.0 could
present. Such a document shows nothing outside it, so its answer is the
first, the screen as is, byte for byte the answer of the commit tagged
`v0.9.0`. That holds of a version 1 document, which cannot spell a group or
a row, and of a version 2 document that writes neither. A host written for
0.9.0 passes no `"supports"` and is handed that answer, and so is a client
whose transport fits it with `fit/2`.

**The tree is presented to a client that names `riddler.screens/2`.** The
amendment above of this date presents a shown group or row as an element
carrying its own `"elements"`. From this entry that is the answer for a
caller whose sets hold `group` and `row`; a caller that names no set, or
only `riddler.screens/1`, is handed the second answer. Its worked example,
`present(document, {:screen, "patron_name"}, root)`, names no set, so it
answers the flattened screen below; the tree it shows is the answer to
`present(document, {:screen, "patron_name", %{"supports" =>
["riddler.screens/2"]}}, root)`. What that amendment leaves to "a later
entry" under "What this does not decide" - what a client that does not know
`group` or `row` is handed, and how a client says which types it knows - is
this entry.

### Typespecs

A contract for the code half, as the record's own typespecs are. Elixir's
typespecs cannot name a literal string key, so the keys are in the
comments.

```elixir
# Riddler.Journey
@typedoc """
Optionally "back" => boolean(), "progress" => %{"step" => pos_integer(),
"of" => pos_integer()}, "supports" => [String.t()], the names of the sets
the client supports, and "sets" => [module()], the host's own set modules.
Other keys are not read.
"""
@type screen_opts :: map()

# opts: optionally "supports" => [String.t()]; other keys are not read.
@spec fit(answer(), map()) :: {:ok, answer()} | {:error, :unknown_status}

# Riddler.Journey.Host
# opts: optionally "supports" => [String.t()], as the client sent it.
@callback present(journey(), opts :: map()) ::
            {:ok, Scope.t(), Journey.answer()} | {:error, :no_such_journey}

@optional_callbacks present: 2
```

Every other type in the record and its amendments is unchanged.

### Worked examples

Patron registration, the screen `"patron_name"` of ADR-0002's amendment of
this date headed "`group` and `row`, containers that survive resolution",
with a root whose `"context"` is `{"first_name": "Ada", "age": 34}`.

Named `riddler.screens/2`, `present(document, {:screen, "patron_name",
%{"supports" => ["riddler.screens/2"]}}, root)` answers the tree of the
amendment above of this date, as it shows it.

Named no set, `present(document, {:screen, "patron_name"}, root)` answers:

```elixir
#=> {:ok,
#    %{
#      "state" => "screen",
#      "screen" => %{
#        "key" => "patron_name",
#        "title" => "Your name",
#        "elements" => [
#          %{"type" => "heading", "key" => "name_card", "level" => 2,
#            "text" => "Name on your card, Ada"},
#          %{"type" => "text_question", "key" => "given_name",
#            "label" => "Given name", "required" => true},
#          %{"type" => "text_question", "key" => "family_name",
#            "label" => "Family name", "required" => true},
#          %{"type" => "text", "key" => "adult_notice",
#            "text" => "Your card is ready the same day."},
#          %{"type" => "button", "key" => "name_next", "label" => "Continue",
#            "outcome" => "name_submitted"}
#        ],
#        "diagnostics" => %{"missing_variables" => [], "undecidable_conditions" => []}
#      },
#      "moves" => %{"outcomes" => ["name_submitted"], "back" => false}
#    }}
```

The group's title is a level 2 heading under the group's key; the row
leaves nothing of its own; the two questions follow in order without their
weights. The submit is the one the tree takes, since a response is keyed by
its question wherever the question sits. `"supports" =>
["riddler.screens/1"]`, `"supports" => []` and `"supports" =>
["riddler.screens/1", "riddler.screens/9"]` each answer the same.
`Riddler.Journey.fit(tree_answer, %{})`, over the tree answer named
`riddler.screens/2` above, answers it too.

The library's own kind. The screen `"card_ready"` shows a `card_preview`,
the kind of the set `library.kinds/1` that ADR-0002's companion amendment
of this date writes, and a button raising `"card_seen"`. With
`"sets" => [Library.Kinds]`:

- `"supports" => ["riddler.screens/2", "library.kinds/1"]`: the screen as
  is, the `card_preview` element among its `"elements"`.
- `"supports" => ["riddler.screens/2"]`: `{:ok, %{"state" => "waiting",
  "reason" => "unsupported_elements"}}`. A `card_preview` is not
  transparent, so nothing replaces it.
- `"supports" => ["riddler.screens/2", "library.kinds/1"]` and no
  `"sets"`: the same refusal, since the call was not passed the set that
  names `library.kinds/1`.

A host that would rather show such a client a screen of its own routes the
refusal in its `present/2`:

```elixir
@impl true
def present(journey, opts) do
  # Builds the Journey's status with opts' "supports" and the library's
  # own sets under "sets", and calls Riddler.Journey.present/3. Where that
  # answers the unsupported_elements refusal, the host may present its own
  # fallback screen instead. Answers {:ok, scope, answer}, or
  # {:error, :no_such_journey}.
end
```

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". The amendment above of this date answers `present(document,
{:screen, "patron_name"}, root)` with a tree; this entry answers the same
call with a flat list. `present/3` at `8ccc751` does not read a
`"supports"` key in a screen status's options; from this entry it does. And
`Riddler.Journey.Host` gains a callback.

### What is unchanged

The status shapes and the refusals they give, `"back"`, `"progress"`, the
waiting answer's `"reason"` and `"retry_after_ms"` as a host supplies them,
the done answer and its `"result"`, the submit and `decode_submit/1`,
`put_context/2`, `Riddler.Journey.Access`, the scope, the diagnostics, a
finding's wire form and every schema under `priv/schemas/` are unchanged.
The four callbacks of `Riddler.Journey.Host` are unchanged. A document of
riddler 0.9.0's vocabulary presented to a caller that names no set answers
as riddler 0.9.0 answered it. The one difference a host written for 0.9.0
can meet is a `"supports"` or `"sets"` key it put in a screen status's
options, which `present/3` did not read at `8ccc751` and reads from this
entry. Decision 6 stands as the note above of 2026-11-26 reads it: fitting
is pure, and the package reads a set from the call and from no store,
process, application configuration or global table. The vocabulary is the
record's: `responses`, `context`, `outcome`, `writes`, `elements`,
`element_key`, and a question owns its `answer_options`.

### What this does not decide

- Which call a transport makes to fit the answer of a start, a submit or a
  back, and how a client of each transport names its sets; each transport's
  own record decides these.
- A core set after `riddler.screens/2`.
- How a client tells the visitor about a refusal, and what a host's fallback
  screen holds; each is the client's or the host's.
- How a client draws a group, a row or a weight, as the amendment above of
  this date leaves it. The fallback of the amendment above of 2026-11-18
  stands for a client that meets, all the same, a type it was not built
  for.
- The transport, identity for the anonymous visitor and streaming, as the
  amendments above leave them.

---

## Amendment, 2026-12-01: a presented screen carries a `hash` of itself for a client that names a set

Status: accepted (2026-12-03, riddler 0.10.0)

Recorded 2026-12-01, bead rd-jpyp. That a presented screen carries a hash,
and nothing else is added for it, was ruled by the operator, 2026-11-30, in
these words: "A hash on a presented screen in core and a nullable hash field
on JourneyScreen, nothing else; the 'unchanged' short answer is seeded until
a client uses it". That the hash is carried only by a screen answer to a
client that names a set was ruled by the operator, 2026-12-02, in these
words: "Put the hash only on a screen answer to a client that names a set; a
no-set answer stays 0.9.0's byte for byte". The member's name is the first
ruling's word. The rest - which members of the answer the hash covers, its
encoding and its textual form, that it is taken after fitting, what naming
a set means here, and the schema's property - is this entry's own, written
2026-12-01 at `proposed` and revised 2026-12-02 for the second ruling.

Every cite below of the package as it stands is read at `33a63b8`. The code
half lands in the same request as this entry; nothing below is citable from
`lib/`, `priv/` or `corpus/` until it is on `main`, so what it adds is
described here, not cited.

### What the record now decides

**A screen answer to a client that names a set carries `"hash"`.** The
amendment above of 2026-11-18 answers which keys a screen answer carries
with `"state"`, `"screen"` and `"moves"`, and the amendment above of
2026-11-23 adds `"progress"` where the host supplied it. This entry answers
that call another way for a client that names a set: its screen answer
carries one more key at its root, `"hash"`, beside `"screen"` and
`"moves"`. A client names a set when the screen status's options carry a
`"supports"` that is a non-empty list of strings, as the amendment above of
this date headed "named type sets, the sets a client supports, and the
answer fitted to them" reads them (the private `supports/1` in
`lib/riddler/journey.ex` at `33a63b8`); `fit/2` reads its own `opts` the
same way.

**A screen answer to a client that names no set is unchanged.** `{:screen,
key}`, options with no `"supports"`, and a `"supports"` that is an empty
list name no set, and the screen answer to them carries no `"hash"` key at
all, not even a null one. The amendment above of this date says that a
document of riddler 0.9.0's vocabulary, presented to a caller that names no
set, answers byte for byte as riddler 0.9.0 answered it; that sentence
stands as written. The reason is the second ruling's: a client built
against riddler 0.9.0 names no set, and it is handed exactly what it was
handed before. A client that names a set is a client written against this
release, and it is the one that can use the hash.

**The hash covers the whole answer as fitted, its own key aside.** It is
taken over the screen answer as the client is handed it: after the screen is
resolved, after `"moves"` and `"progress"` are put on it, and after it is
fitted to the client's sets by the three answers of the amendment above of
this date. It covers every other member the answer carries: `"state"`,
`"screen"` with its `"key"`, `"title"`, `"elements"` and `"diagnostics"`,
`"moves"` and, where present, `"progress"`. Every one is covered because a
client is built to read every one: a changed element, a changed outcome, a
`"back"` turned on or a step moved on is a screen the client draws
differently, and a client that holds a screen tells from the hash alone
whether a later answer hands it the same one. The diagnostics are covered
too, since they ride inside `"screen"` and a client is handed them with it.
Two clients naming different sets may be handed different hashes for one
step, since each is handed a different answer.

**The hash is the SHA-256 digest of a canonical form, in lowercase
hexadecimal.** The answer, with its `"hash"` removed, is written in the
canonical byte form `Riddler.Corpus.canonical/1` writes at `33a63b8`
(`lib/riddler/corpus.ex`), the form every corpus file and every schema
under `priv/schemas/` is held to. In that form an object's members are
written in ascending order of their keys' bytes, each on a line of its own
as the key, a colon, a space and the value, indented two spaces deeper than
the object that holds it; a list's items are written one to a line the same
way; every such line but the last of its object or list ends in a comma; an
empty object is `{}` and an empty list `[]`; and the whole ends in one
newline. A string, a number, `true`, `false` and `null` are written as the
JSON encoder Elixir ships writes them: a string in UTF-8 with `"`, `\` and
each character below U+0020 escaped and no other, an integer in decimal,
and a float in the shortest form that reads back as itself, a whole one
with `.0`. The SHA-256 digest of those bytes, written as 64 lowercase
hexadecimal digits with no prefix, is the hash. No term encoding is hashed:
the order an Elixir map holds its keys in is not a contract, and the
canonical form's order is. The code half moves the layout into the package's
one encoder module, so the corpus and the hash are written by one function.

**The hash depends on the answer and on nothing else.** It reads no clock,
no process, no counter and nothing of the root the answer does not carry,
so the same document, status and root presented again answer the same hash,
on any call and in any process. A secret question's element carries
`"held"` and none of its response, as the record decides, so no secret
reaches the hash.

**Only a screen answer carries it.** A waiting answer and a done answer
carry no `"hash"`, the `unsupported_elements` refusal of the amendment above
of this date included, since none of them hands a client a screen to hold.

**`fit/2` takes the hash again over what it keeps.** The amendment above of
this date says that `fit/2` answers a screen answer every type of which is
supported as it is. This entry answers that call another way: where `opts`
names a set, a screen answer `fit/2` keeps, flattened or not, carries the
hash of what it keeps, taken as above; where `opts` names none, it carries
no `"hash"`. Either way a `"hash"` it was handed with is never read and
never kept. So an answer fitted by a transport and the answer `present/3`
gives for the same sets carry the same hash or the same absence of one, a
flattened screen never carries the hash of the tree it came from, and
fitting an answer twice still answers what fitting it once does.

**The hash is the same whichever transport carries it.** It is taken in this
package, by `present/3` and by `fit/2`, and nowhere else. A transport hands
a client the answer one of them, or a host's `present/2`, gave, as the
amendment above of this date says, and takes no hash of its own, so one
answer carries one hash whether it reaches the client through a LiveView
or over GraphQL. How a transport puts the hash on its own wire is that
transport's record's to decide.

**The presented answer's schema names it.** `presented-answer.schema.json`
(at `33a63b8`) gains a definition `hash`, a string matching
`^[0-9a-f]{64}$`, described as the digest above and as carried only for a
client that named a set; the screen state's properties gain `hash`,
referring to it, and its `required` stays `"screen"` and `"moves"`, so a
screen answer without it validates as before. The waiting state and the
done state each list `hash` among the keys they may not carry. Because no
schema forbids a key it does not name, as the amendment above of 2026-11-18
decides, a screen answer carrying the key validates against an earlier
release's schema too, and a client built to that schema meets an unknown
key it may ignore.

**The corpus pins it, and its absence.** Every presentation case whose
stated answer is a screen answer to a client that names a set states its
hash, so a second runtime is held to the same digest of the same canonical
form; every screen case whose client names no set states no hash, so a
second runtime is held to leaving it off. The cases riddler 0.9.0 carried,
held as a family of their own for a caller that names no set, are
unchanged and still compared byte for byte.

### Typespecs

A contract for the code half, as the record's own typespecs are. Elixir's
typespecs cannot name a literal string key, so the keys are in the
comments.

```elixir
# Riddler.Journey
@typedoc """
"state" => "screen" | "waiting" | "done"; only when "state" is "screen",
"screen" => screen() and "moves" => moves(); only where the client named a
set, "hash" => String.t(); and, only where the host supplied it,
"progress" => %{"step" => pos_integer(), "of" => pos_integer()}; only on a
waiting answer, and each only where the host supplied it, "reason" =>
String.t() and "retry_after_ms" => non_neg_integer(); and only on a done
answer, and only where the host supplied it, "result" => map().
"""
@type answer :: %{
        required(String.t()) => String.t() | non_neg_integer() | screen() | moves() | map()
      }
```

`present/3`'s and `fit/2`'s specs are unchanged. Every other type in the
record and its amendments is unchanged.

### Worked examples

Patron registration, a screen holding one button, presented to a client
that names the first core set, `present(document, {:screen,
"patron_details", %{"supports" => ["riddler.screens/1"]}}, %{})`:

```elixir
#=> {:ok,
#    %{
#      "state" => "screen",
#      "screen" => %{
#        "key" => "patron_details",
#        "title" => "Get your library card",
#        "elements" => [
#          %{"type" => "button", "key" => "details_next",
#            "label" => "Continue", "outcome" => "details_submitted"}
#        ],
#        "diagnostics" => %{"missing_variables" => [], "undecidable_conditions" => []}
#      },
#      "moves" => %{"outcomes" => ["details_submitted"], "back" => false},
#      "hash" => "36a37ffc8638e2b2332704218ea1790820fb938b0938cf19adbd029206dd6192"
#    }}
```

The hash is the digest of these bytes, the answer above without its
`"hash"` in the canonical form:

```json
{
  "moves": {
    "back": false,
    "outcomes": [
      "details_submitted"
    ]
  },
  "screen": {
    "diagnostics": {
      "missing_variables": [],
      "undecidable_conditions": []
    },
    "elements": [
      {
        "key": "details_next",
        "label": "Continue",
        "outcome": "details_submitted",
        "type": "button"
      }
    ],
    "key": "patron_details",
    "title": "Get your library card"
  },
  "state": "screen"
}
```

followed by one newline. Presented again, the answer and its hash are the
same. Presented with `"back"` true beside the same `"supports"`, `"moves"`
carries `"back"` `true` and the hash is another. Presented to a client that
names no set, `present(document, {:screen, "patron_details"}, %{})`, the
answer is the one above without its `"hash"` line, byte for byte what
riddler 0.9.0 answered. The answer for `:waiting`, and the
`unsupported_elements` refusal for a client naming only a set the package
does not know, carry no `"hash"`.

The screen `"patron_name"` of the amendment above of this date carries one
hash in its tree, presented to a client naming `riddler.screens/2`, and
another flattened, presented to a client naming `riddler.screens/1`;
`fit/2` of the tree answer with `riddler.screens/1` named answers the
flattened answer with the flattened answer's hash, and with no set named
answers it with no hash.

### Why an amendment and not a note

`docs/adr/README.md` states the test: an entry is an Amendment where "the rule
stated above answers a call one way, and this entry answers the same call
another". It is the test the amendment above of 2026-11-24 headed "a
presented screen's diagnostics may carry `undecidable_checks`" applies under
the same heading: there Decision 3 and an amendment answered which lists a
presented screen's diagnostics carry with two, and that entry answered it
with a third. Here the amendments above answer which keys a screen answer
carries with `"state"`, `"screen"`, `"moves"` and `"progress"`; this entry
answers it, for a client that names a set, with one more key, `"hash"`. And
`fit/2`, which answers a fully supported screen answer as it is, from this
entry answers it with its hash taken again where a set is named.

### What is unchanged

The status shapes and the refusals they give, the screen as resolved and as
fitted, `"moves"`, `"back"`, `"progress"`, the waiting answer and its
`"reason"` and `"retry_after_ms"`, the `unsupported_elements` refusal, the
done answer and its `"result"`, the submit and `decode_submit/1`,
`put_context/2`, `Riddler.Journey.Access`, `Riddler.Journey.Host` and its
callbacks, the scope, the diagnostics, a finding's wire form and every
schema under `priv/schemas/` but the presented answer's are unchanged.
Every member a screen answer carried before this entry is carried as
before; for a client that names a set only `"hash"` is added beside them,
and for a client that names none nothing is added, so its answer to a
document of riddler 0.9.0's vocabulary is still riddler 0.9.0's byte for
byte. `Riddler.Journey` gains no function and no argument. Decision 6
stands: the hash is pure, and the package reads no clock, store or process
to take it. The vocabulary is the record's: `responses`, `context`,
`outcome`, `writes`, `elements`, `element_key`, and a question owns its
`answer_options`.

### What this does not decide

- A short answer telling a client that the screen it holds is unchanged,
  sent in place of the screen. The first ruling above leaves it seeded
  until a client uses it; no such answer exists, and no state, key or
  argument is added for it.
- How a transport carries the hash on its own wire, and whether a client
  sends it back; each transport's own record decides these.
- How a client uses the hash: whether it keeps a screen it holds, re-renders
  it, or keeps a draft across it, is the client's.
- The transport, identity for the anonymous visitor and streaming, as the
  amendments above leave them.

---

Noted 2026-12-02. The amendments above headed "a presented screen's elements
are a tree" and "named type sets, the sets a client supports, and the answer
fitted to them" move from `proposed` to `accepted`, each Status line flipped in
place and nothing else in them reworded. The amendment above headed "a
presented screen carries a `hash` of itself for a client that names a set"
stays `proposed`, and this note does not touch it. The record's own Status
stays accepted, and its row in `docs/adr/README.md` is unchanged. The flip was
decided by the conductor under a standing consent, 2026-12-02. Each shipped in
riddler 0.10.0, the commit tagged `v0.10.0` (`e3a656a`) and published on Hex,
and each was re-verified at that commit, every cite re-located by anchor and
every worked example run.

**A presented screen's elements are a tree.** Its code half is `ddc8c4e` (the
tree presented, and the presented answer's schema), `4701bf4` and `7199e37`
(`weight` presented on a row's child alone) and `98a2830` (`"outcomes"` read
depth-first). What was read:

- `present/3` naming `riddler.screens/2` answers the worked example's tree as
  written, beside the `"hash"` the amendment headed "a presented screen
  carries a `hash` of itself for a client that names a set" adds.
- `"outcomes"` lists buttons before a group, inside it, inside a row under it
  and after it in document order; with `name_next` written inside
  `name_card` the outcomes are the same. The worked submit decodes with
  `decode_submit/1` as it did.
- `priv/schemas/presented-answer.schema.json` enumerates `group` and `row`,
  each requiring `"key"` and `"elements"`, a non-empty list of the schema's own
  elements; a group's `"title"` and `"style"` are strings, a row's `"align"`
  and `"justify"` each its set's members; `"weight"` is a number above zero on
  any element, described as carried on a row's child only.
- A no-set answer is held to riddler 0.9.0's by
  `test/fixtures/present-0.9.0.json`, the presentation cases at `fde4a57`,
  which `test/riddler/corpus_test.exs` compares byte for byte.

**Named type sets, the sets a client supports, and the answer fitted to
them.** Its code half is `2ed0499` (the sets read, the three answers, `fit/2`
and the optional `present/2`) and `bc6b97f` (a host's sets under `"sets"`).
What was read:

- Named no set, `present/3` answers the flattened worked example exactly,
  its heading at level 2 under `name_card`; `"supports" => []` answers the
  same, and so does `fit/2` of the tree answer with `%{}`; fitting it twice
  answers what fitting it once does.
- A titled group at depth 3, flattened, is a level 4 heading; a group's
  accessible label, a row's hints and a child's `weight` are dropped; a
  missing variable in a replaced title is still reported; a flattened screen
  answer keeps the `"progress"` supplied, and the refusal carries no
  `"screen"`, `"moves"` or `"progress"` with them supplied.
- A `"supports"` that is not a list, or a list holding a non-string, and a
  `"sets"` that is not a list are `{:error, :unknown_status}`; `fit/2`
  answers the same for such a `"supports"`, and a waiting answer as it is.
- The library's kind answers each of its three bullets as written.
- `Riddler.Journey.Host` declares `present/2` optional beside its four
  callbacks, whose specs are unchanged since `fde4a57`.

These sentences are read, not changed:

- **The tree's worked example.** The tree amendment's worked example calls
  `present(document, {:screen, "patron_name"}, root)` and shows the tree.
  That call names no set, and the named-sets amendment, accepted the same day,
  says by name that it answers the flattened screen, the tree being the answer
  for a caller naming `riddler.screens/2`.
- **No function and no argument.** The tree amendment says `Riddler.Journey`
  gains none. That holds of it; the named-sets amendment adds `fit/2` and the
  keys `"supports"` and `"sets"` of a screen status's options, and says so.
- **The answer's `"reason"`.** The tree amendment counts it among what is
  unchanged; the named-sets amendment gives it a value the package writes
  itself, `unsupported_elements`, and says so.
- **The hash.** The named-sets amendment says that a client naming
  `riddler.screens/2` is handed the tree "as it shows it"; that
  `"supports" => ["riddler.screens/1"]`, `"supports" => []` and
  `"supports" => ["riddler.screens/1", "riddler.screens/9"]` each answer the
  same; that `fit/2` answers a screen answer every type of which is supported
  as it is; and that every schema under `priv/schemas/` is unchanged. From
  `dce66db`, in riddler 0.10.0, a screen answer to a client naming a set,
  `present/3`'s or `fit/2`'s, also carries `"hash"`, taken again by `fit/2`
  over what it keeps, and `presented-answer.schema.json` gains an optional
  `hash` (the private `supports/1` and the public `fit/2` in
  `lib/riddler/journey.ex`). So the first and the third of those three
  answers carry a hash and the second does not, each otherwise the same; a
  tree answer fitted with a set named carries the hash of what it keeps. The
  amendment headed "a presented screen carries a `hash` of itself for a
  client that names a set" names each of these changes in its own text; its
  Status stays `proposed`, and the code it names is on `main` and in the
  release.
- **Their own status.** Each amendment's opening paragraph calls its own part
  written "at `proposed`". It was written so; it now reads accepted, by this
  note.
- **What is described and not cited.** Each says nothing it adds is citable
  from `lib/`, `priv/` or `corpus/` until the code lands. All of it has
  landed, at the commits above.

---

Noted 2026-12-03. The amendment above headed "a presented screen carries a
`hash` of itself for a client that names a set" moves from `proposed` to
`accepted`, its Status line flipped in place and nothing else in it
reworded. The record's own Status stays accepted, and its row in
`docs/adr/README.md` is unchanged. The note above of 2026-12-02 left it
`proposed`: a record whose decision is cryptographic, an algorithm or
parameter choice among them, is flipped on the operator's own reading, and
the amendment names SHA-256. That rule does not hold it. The hash is a
content digest of the screen, by which a client tells whether a later
answer hands it the same screen, and not a security choice; so it was ruled
by the operator, 2026-12-03, who decided the flip. It shipped in riddler
0.10.0, the commit tagged `v0.10.0` (`e3a656a`) and published on Hex, and
was re-verified at that commit, every cite re-located by anchor and every
worked example run.

**A presented screen carries a `hash` of itself for a client that names a
set.** Its code half is `dce66db`: the hash taken by `hash/1` over
`canonical/1` in `lib/riddler/encoding.ex`, the one encoder module, which
`Riddler.Corpus.canonical/1` now calls; the private `supports/1` and the
public `fit/2` in `lib/riddler/journey.ex`. What was read:

- The worked example's `present/3` naming `riddler.screens/1` answers the
  screen shown with the hash written there,
  `36a37ffc8638e2b2332704218ea1790820fb938b0938cf19adbd029206dd6192`, and
  that hash is the SHA-256 digest of `canonical/1`'s bytes for the answer
  without it. Presented again, the answer and its hash are the same; with `"back"`
  true, `"moves"` carries `"back"` `true` and the hash is another.
- Naming no set, by `{:screen, "patron_details"}` or a `"supports"` that is
  an empty list, the answer carries no `"hash"` and is otherwise the one
  above. The waiting answer, and the `unsupported_elements` refusal to a
  client naming only `library.kinds/1`, carry none.
- The screen `"patron_name"` answers one hash in its tree to a client
  naming `riddler.screens/2` and another flattened to one naming
  `riddler.screens/1`. `fit/2` of the tree answer with `riddler.screens/1`
  named answers the flattened answer with its hash, and with no set named
  answers it with none; fitting twice answers what fitting once does, and
  a hash `fit/2` is handed with is not kept.
- `priv/schemas/presented-answer.schema.json` defines `hash` as a string
  matching `^[0-9a-f]{64}$`; the screen state's properties name it and its
  `required` stays `"screen"` and `"moves"`; the waiting and done states
  each list `hash` among the keys they may not carry.
- In `corpus/journey/present.json`, of the 49 cases whose answer is a
  screen, the 8 whose client names a set state a hash and the 41 whose
  client names none state none.

These sentences are read, not changed:

- **The code half.** The amendment says its code half lands in the same
  request and that nothing it adds is citable until it is on `main`. It
  landed at `dce66db`, and is cited above.
- **Its own status.** The amendment's opening paragraph calls its own part
  written "at `proposed`". It was written so; it now reads accepted, by this
  note.
