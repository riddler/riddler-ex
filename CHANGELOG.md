# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Entries for unreleased work are not written here directly. Each issue drops a
fragment in [`changelog.d/`](https://github.com/riddler/riddler-ex/blob/v0.3.0/changelog.d/README.md); the fragments are assembled
into a version section at release. See that README for the format and for when a
change warrants an entry at all.

## [0.10.0] 2026-12-02

A minor release that adds two containers and the sets of element types. A
version 2 screen document may carry a `group` and a `row`; a client names the
sets of element types it supports, `riddler.screens/1` or `riddler.screens/2`,
and is handed a screen fitted to them; a host writes its own element types as a
type set and passes it wherever it admits, resolves, validates or presents;
`mix riddler.authoring` writes the authoring schema and the element
instructions once more for each set; and a screen answer to a client that
names a set carries a content hash. A document presented to a caller that
names no set answers as riddler 0.9.0 answered it, except for the changes
listed under Changed and Fixed.

### Added

- A version 2 screen document may carry two containers that survive resolution: `group`, a titled vertical run of elements with an optional `style` hint (`card` and `plain` offered), and `row`, its elements side by side with `align` (`start`, `center`, `end`, `stretch`) and `justify` (`start`, `center`, `end`, `space_between`) hints; a version 1 document refuses both as `document.unknown_type`.
- A shown group or row is kept in the resolved screen, and in the answer `Riddler.Journey.present/3` gives to a caller whose sets hold `group` and `row`, where the document wrote it, carrying its shown `elements` (a caller naming no set is handed the flattened screen, as below); one with no shown child is absent, and a hidden one hides everything under it. The presented-answer schema enumerates both, and the authoring schema takes both in a version 2 document.
- `validate/1` refuses a row that is a row's child (`document.row_in_row`), a group or row inside three or more others (`document.container_too_deep`), and a `weight` on an element that is not a row's child (`document.weight_outside_row`); an `align` or `justify` outside its set, or a row's child's `weight` that is not a number above zero, is `document.invalid_hint`. Admission carries `weight` onto a row's child alone and drops it elsewhere, as before.
- `Riddler.Journey.present/3` reads `"supports"` in a screen status's options, the names of the sets of element types the client supports: `"riddler.screens/1"`, the eleven types riddler 0.9.0 presented, and `"riddler.screens/2"`, those and `group` and `row`. Naming no set, or an empty list, is naming `"riddler.screens/1"`; a name the package does not know adds no type; a `"supports"` that is not a list of strings is `{:error, :unknown_status}`.
- A screen answer is fitted to the supported types: handed as is where every shown element's type is supported, or with every unsupported `group` and `row` replaced by its shown children in order, a titled group's title first presented as a `heading` under the group's key at the group's depth plus one, or, where an element of another unsupported type is shown, as `%{"state" => "waiting", "reason" => "unsupported_elements"}` with no retry.
- `Riddler.Journey.fit/2` fits an answer a transport already holds to the sets a client named, over the package's own sets; fitting twice answers what fitting once does.
- `Riddler.Journey.Host` gains an optional `present/2` callback, `present(journey, opts)` with the client's `"supports"` in `opts`, for a host that fits its own answers or routes the refusal to a fallback screen of its own; a host written against the four callbacks keeps compiling and working, and a transport fits its `present/1` answer with `fit/2`.
- `mix riddler.authoring` writes the authoring schema and the element instructions once more for each of the package's own type sets, under `priv/authoring/riddler.screens/1/` and `priv/authoring/riddler.screens/2/`, each enumerating that set's types alone; the pair at the top of `priv/authoring/` is unchanged.
- `mix riddler.authoring --set <module> --into <dir>`, run in a host's project, writes the same pair for each host type set under `<dir>/<set name>/`, enumerating the registry's types and the set's kinds, each kind described by the fragment its set's `schema/1` gives; `--check` reports a file that is missing or differs.
- `Riddler.Screens.validate_screen/3,4` validates every question shown inside a `group` or a `row`, its checks evaluated and its response read by its key wherever it sits, and reads a pressed button's `validates` wherever the button sits; a document with no group and no row validates as before.
- `document.duplicate_outcome` compares two buttons under one `group` or one `row`, a group that is a variant's candidate included; buttons in different arms of one `variant` stay exempt, and a document with no group and no row is refused or admitted as before.
- The `"moves"` of a screen `Riddler.Journey.present/3` answers lists the outcome of every shown button inside a `group` or a `row`, depth-first in document order; a screen with no group and no row lists its outcomes as before.
- A screen answer `Riddler.Journey.present/3` gives to a client that names a set (a screen status's options carrying a non-empty `"supports"`) carries `"hash"` at its root, beside `"screen"` and `"moves"`: the SHA-256 digest, as 64 lowercase hexadecimal digits, of the answer as fitted to the client's sets, its own `"hash"` left out, written in the canonical form every corpus file is held to (keys sorted, two spaces of indent, one trailing newline). It covers `"state"`, `"screen"` with its elements and diagnostics, `"moves"` and `"progress"`, so a client holding a screen can tell from the hash whether a later answer hands it the same one; presenting the same document, status and root again answers the same hash. A waiting or done answer, the `unsupported_elements` refusal included, carries none.
- A screen answer to a client that names no set is unchanged: it carries no `"hash"` key, and a document of riddler 0.9.0's vocabulary is presented to such a client byte for byte as riddler 0.9.0 presented it.
- `Riddler.Journey.fit/2` puts the same hash on a screen answer it keeps where `opts` names a set, taken over what it keeps, leaves it off where `opts` names none, and never keeps a hash it was handed with.
- The presented-answer schema gains an optional `hash` property on a screen state, a string of 64 lowercase hexadecimal digits, and forbids it on a waiting or a done state.
- `Riddler.Screens.TypeSet`, a behaviour for a host's own element types: a set module answering its name (`<host>.<name>/<n>`, its owner not `riddler`), its kinds (a map from the type name a document spells to a module implementing `Riddler.Screens.Type`) and a JSON Schema fragment per kind.
- `Riddler.Screens.Document.admit/2` and `Riddler.Screens.Document.validate/2` take the host's sets under `:sets` in a keyword list: an element whose type is a kind of a passed set is admitted with the fields its module names, in a version 1 or a version 2 document, and validated by its module, as a leaf that is neither a question nor a button: an `elements`, `required` or `format` its module names is not one of its fields. With no set passed, a host's type is `document.unknown_type` as before.
- `Riddler.Screens.resolve/3` and `Riddler.Screens.resolve_screen/4` take the same `:sets`; a host's kind resolves as any leaf does, its template fields rendered and its other fields carried.
- `Riddler.Journey.present/3` reads the host's sets under `"sets"` in a screen status's options: a name in `"supports"` that is a passed set's name holds that set's kinds, and a host's kind the client's sets do not hold is never flattened away but answered with the `unsupported_elements` refusal. A `"sets"` that is not a list is `{:error, :unknown_status}`.
- A set a call cannot read raises `ArgumentError` naming the set: among them a name out of shape, a set owned by `riddler`, a kind named like a registry type, and two passed sets sharing a name or a type name. Nothing is read from application configuration, a process or a global table.

### Changed

- A version 2 document that carries `weight` on an element that is not a row's child, which riddler 0.9.0 admitted with the field dropped, is now refused as `document.weight_outside_row`: remove the `weight`, or put the element in a row.
- `Riddler.Screens.upgrade/1` of a version 1 document carrying `weight`, which version 1 admits with the field dropped, gives a document refused as `document.weight_outside_row`: remove the `weight` before upgrading, or put the element in a row after.
- `Riddler.Screens.upgrade/1` of a version 1 document carrying an element of type `group` or `row`, refused there as `document.unknown_type`, gives a document refused as `document.other_version_spelling` where that element carries `nodes`, empty or not, and as `document.missing_field` (its `field` `elements`) where it carries none: rename or remove that element before upgrading.
- A version 2 document that writes a `group` or a `row`, presented to a caller that names no set or only `"riddler.screens/1"`, is handed the flattened screen rather than the tree; name `"riddler.screens/2"` in `"supports"` to be handed the tree. A document of riddler 0.9.0's vocabulary, presented to a caller that names no set, answers exactly as riddler 0.9.0 answered it.
- A `"supports"` key in a screen status's options, which riddler 0.9.0 did not read, is now read: one that is not a list of strings is `{:error, :unknown_status}`, and a list naming only sets the package does not know is answered with the `unsupported_elements` refusal for any screen that shows an element. A host that put a `"supports"` key in those options for its own use drops or renames it.
- A document `Riddler.Screens.Document.validate/1` refuses, whose screen shows an element of a type no named set holds (a type the registry does not know, or, to a caller that names no set, a `group` or `row` in a version 1 document), is presented as the `unsupported_elements` refusal rather than as a screen carrying that element.
- A `"sets"` key in a screen status's options, which riddler 0.9.0 did not read, is now read by `Riddler.Journey.present/3`: one that is not a list is `{:error, :unknown_status}`, and a list holding anything that is not a type set raises `ArgumentError`. A host that put a `"sets"` key in those options for its own use drops or renames it.

### Fixed

- An element's or a screen's `key`, and a check's `code`, that ends in a newline is refused at admit, as `document.invalid_key` and `document.invalid_check` respectively, as any other key or code out of its shape is. riddler 0.9.0 and earlier admitted such a key (and 0.9.0 such a code) and carried it as written, newline included. A document carrying one is now refused: remove the trailing newline from the key or the code. The authoring schema's key and code patterns refuse it too.

## [0.9.0] 2026-11-26

A minor release that adds to the vocabulary. A screen may carry the display
types `image`, `divider` and `link`, an `image` and a `link` held to one URL
rule. A text question takes the `date`, `time` and `datetime` formats and the
`style` and `step` hints; a `text` takes a `style` hint, a choice question
takes `chips` as a `style`, a `searchable` hint and an option `description`;
any element may carry an `accessible_label` and an `accessible_description`;
and a question may carry `checks`, conditions its author writes, evaluated at
validation, a check the root does not decide reported in `undecidable_checks`.
The package also ships a strict authoring schema and per-type instruction
text, generated from the type registry by `mix riddler.authoring`. A document
that uses none of them resolves and validates as in 0.8.0, apart from the one
fix: a `min` or `max` that is not a number under the `integer` or `number`
format is now refused at admit. A document written for 0.8.0 that already
carried one of the new fields, which 0.8.0 dropped at admit, now has it read,
and refused where it is not in its shape.

### Added

- The `image` element type, in a document of either `schema_version`: a required `src` and a required `alt`, a template whose empty string marks the image decorative, and the optional hints `size` and `fit`, which a renderer reads. A screen that uses no image resolves and validates as before.
- One URL rule for an image's `src`: an `https://` URL naming a host, a host-relative URL beginning with a single `/`, or, written in the document itself, a base64 `data:` image of type `image/png`, `image/jpeg`, `image/gif` or `image/webp` of at most 65,536 bytes. Any other scheme, `http:`, `javascript:` and `data:image/svg+xml` among them, is refused, as is a URL carrying whitespace, a control character, template syntax, or, in an `https://` URL, a backslash; nothing is trimmed or rewritten.
- A `src` beginning `context.` is a path, read from the context when the image is shown; where it reaches no `https://` or host-relative URL, the image is left out of the resolved screen and the path, never the value, is reported in `missing_variables`.
- The refusals an image brings: `document.invalid_url` for a literal `src` the rule refuses, `document.invalid_context_path` for a `src` beginning `context.` that is not a path under it, `document.invalid_hint` for a `size` or `fit` that is not a string, `document.invalid_template` for an `alt` outside the template subset, and `document.missing_field` for an image without `src` or `alt`.
- The presented-answer schema enumerates `image`, requiring its `key`, `src` and `alt` as strings and typing `size` and `fit` as strings. An answer carrying an image still validates against an earlier release's schema, and a client built to it does not render the image.
- The `date`, `time` and `datetime` formats on a `text_question`: `date` is `YYYY-MM-DD`, a calendar date that exists; `time` is `HH:MM` or `HH:MM:SS`, 24-hour; `datetime` is a date and a time joined by `T`, then `Z` or an offset `+HH:MM` or `-HH:MM`, with no fraction of a second and no lower-case `t` or `z`. The response stays the string the visitor typed, read with the whitespace around it set aside; one that is not a string in the format's shape is `response.format`, and one before `min` or after `max` is `response.out_of_range`, both bounds inclusive. A `time` written `HH:MM` is the same time as `HH:MM:00`, and two `datetime` values are compared as the instants they name.
- The refusal the date and time formats bring: `document.invalid_bound`, its `field` the bound, for a `min` or `max` on a date, time or datetime question that is not a string in the format's shape, and, its `field` `"max"`, for a `min` after its `max`. A bound under a format that reads none is still consulted by nothing and raises nothing.
- The presented-answer schema enumerates `date`, `time` and `datetime` among a text question's formats. An answer carrying one of them does not validate against an earlier release's schema; a screen that uses none of them validates against both.
- `accessible_label` and `accessible_description` on every element, of every type, in a document of either `schema_version`: each optional and each a template in the subset. `accessible_label` is the name an assistive technology gives the element where its visible text is not enough, and `accessible_description` a longer account it may read after the name. Each is rendered at resolve, a missing variable reported under the element's key, and the resolved and presented element carries each only where the document wrote it. A `variant` carries its winner's pair, not its own.
- The refusals these fields bring: `document.invalid_template` for an accessible field that is not a string or holds a construct outside the template subset, and `document.secret_reference` for one that names a secret question's response. A document that uses neither field is admitted, validated, resolved and presented as before.
- The screen document schema describes both fields on every element and types neither, so a value that is not a string is the finding above against an admitted document. The presented-answer schema types both as strings on every type it enumerates; an answer carrying either still validates against an earlier release's schema.
- A question may carry `checks`, a list of conditions its author writes, each an object of a predicator `condition` over `context` and `responses`, an author's `code` in the `check.` namespace and a plain-string `message`. Every question type takes it. Response validation evaluates a shown question's checks after its built-in checks, against the root an element's condition reads, so no check reads a secret question's response: the first check the root decides false raises one finding, its `code` the check's, its `field` `"checks"`, its `author_message` the check's `message`, and a `message` that quotes no response. A question a condition hid, a question the built-in checks already refuse, and a question whose response is nothing answered have none of their checks evaluated.
- A check the root does not decide raises no finding and is reported in a third list of the diagnostics, `undecidable_checks`, an entry of the question's `key`, the check's `code` and its `condition`, on what `resolve/2`, `resolve_screen/3` and `Riddler.Journey.present/3` answer. The key is there only where it holds an entry, so a screen with no check, or none undecided, resolves and presents exactly as before. The presented-answer schema names it as an optional property, and no resolved or presented question carries `checks`.
- The refusals checks bring: `document.invalid_check`, its `field` `"checks"`, for `checks` on an element that is not a question, `checks` that is not a list, an entry that is not an object or lacks a `condition`, `code` or `message`, a `code` outside the `check.` namespace (a code this package raises included), a `message` that is not a string or is empty, and a `code` another check on the same question already carries; and `document.invalid_condition` and `document.secret_reference`, their `field` `"checks"`, for a check's condition that is not a string, does not parse, or reads a secret question's response.
- A host whose documents already carry a `checks` key, which riddler 0.8.0 dropped on every element: a well-formed `checks` on a question is now enforced when a response is validated, and any other `checks` is now refused by `Riddler.Screens.Document.validate/1`. Remove a `checks` key a document does not mean, or write it in the shape above.
- `style` on a `text_question`, a hint a renderer owns: `multiline`, a field for more than one line of text, and `slider` and `stepper`, read with the `integer` and `number` formats, are the names offered. The hint stays open: any string is passed through to the renderer, and a renderer that draws no slider or stepper draws the field it would draw with no `style`.
- `step` on a `text_question`, a hint for the increment a slider or a stepper moves by, read only with the numeric formats: with `integer` an integer above zero, a number with no fractional part counting as one, and with `number` a number above zero. With any other format, or none, a `step` that is a number is consulted by nothing, and one that is not a number is refused. Response validation does not read it: a response between the bounds is accepted whatever the step. The resolved and presented question carry `style` and `step` where the document wrote them.
- The refusals these fields bring: `document.invalid_style` for a text question's `style` that is not a string, and `document.invalid_step`, its `field` `"step"`, for a `step` that is not a number, whatever the format, and for one under the `integer` or `number` format that is not a number above zero, or, under `integer`, has a fractional part. A document that uses neither field is admitted, validated, resolved and presented as before.
- The presented-answer schema types a text question's `style` as a string and its `step` as a number. An answer carrying either still validates against an earlier release's schema.
- `chips` is offered as a name for a choice question's `style`, for either `select`. The hint stays open: any string is passed through to the renderer, as before.
- `searchable` on a choice question, a boolean hint, false when absent: true asks a renderer to let the visitor filter the options. It changes nothing a response is checked against. The resolved and presented question carry it where the document wrote it.
- `description` on an authored option of a choice question, beside `value` and `label`: a template in the subset, a line a renderer shows under the option's label, rendered at resolve with a missing variable reported under the question's key. An option read from context by `answer_options_from` carries its value and label only; a `description` in the host's list is not read.
- The refusals these fields bring: `document.invalid_hint` for a `searchable` that is not a boolean; `document.invalid_template` for an option `description` that is not a string or holds a construct outside the template subset; and `document.secret_reference` for an option `description` that names a secret question's response. A document that uses none of them is admitted, validated and resolved as before.
- The presented-answer schema types a choice question's `searchable` as a boolean and an option's `description` as a string. An answer carrying either still validates against an earlier release's schema.
- The `divider` element type, in a document of either `schema_version`: a rule between the elements around it, carrying no field of its own; it resolves to its `type` and `key`.
- The `link` element type, in a document of either `schema_version`: a required `label`, a template, a required `href`, and an optional `style` hint, `inline` and `button` being the names offered. A link raises no outcome: an `outcome`, `writes` or `validates` written on one is dropped at admit, and a presented screen never lists a link among its `outcomes`.
- A link's `href` is held to the image's URL rule with no `data:` form: an `https://` URL naming a host or a host-relative URL beginning with a single `/`, and nothing else. An `href` beginning `context.` is a path, read from the context when the link is shown; where it reaches no such URL, the link is left out of the resolved screen and the path, never the value, is reported in `missing_variables`.
- `style` on a `text`, a hint a renderer owns: `body` and `caption` are the names offered, and a text with none is `body`. A text with no `style` resolves with none.
- The refusals a link, a divider and a text style bring: `document.invalid_url` for a literal `href` the rule refuses, a `data:` URL among them; `document.invalid_context_path` for an `href` beginning `context.` that is not a path under it; `document.invalid_style` for a link's or a text's `style` that is not a string; `document.invalid_template` for a link's `label` outside the template subset; and `document.missing_field` for a link without `label` or `href`. A divider brings none of its own. A document that uses none of these types or fields is admitted, validated and resolved as before.
- The presented-answer schema enumerates `divider` and `link`, requiring a divider's `key` and a link's `key`, `label` and `href` as strings, and types a link's and a text's `style` as strings. An answer carrying either type still validates against an earlier release's schema, and a client built to it does not render that element.
- An authoring schema, `priv/authoring/screen-authoring.schema.json`, that an authoring tool validates a screen document against while it is written: the element types are enumerated, each type takes exactly the fields the type registry names for it and the fields every element shares, and a field the runtime does not read is refused rather than dropped. A document `Riddler.Screens.Document.validate/1` accepts, and carrying no field it drops, validates against it. The transport schema, `priv/schemas/screen-document.schema.json`, is unchanged, and `type` stays an open string there.
- Element instructions, `priv/authoring/screen-elements.md`: a short plain text per element type, saying what the type is and the fields it requires and takes. Both files are generated from the type registry by `mix riddler.authoring`, ship in the package, and are never edited by hand; `mix riddler.authoring --check` reports a committed copy that differs.

### Changed

- A document written for 0.8.0 that already carried `accessible_label` or `accessible_description` had it dropped at admit; it is now read, rendered, and refused as above where it is not a template.
- A document written for 0.8.0 that already carried `style` or `step` on a text question had it dropped at admit; it is now kept, and refused as above where it is not in its shape.
- A 0.8.0 document whose authored options already carried a `description` had it dropped at admit; it is now kept, rendered at resolve and presented, and refused as `document.invalid_template` when it is not a string or holds a construct outside the template subset.

### Fixed

- A `min` or `max` that is not a number on a question whose format is `integer` or `number` is refused at admit as `document.invalid_bound`, its `field` the bound. riddler 0.8.0 admitted it and it bounded nothing, so a document carrying one, such as `"min": "18"` or `"max": null`, is now refused: write the bound as a number, or leave it out. A numeric `min` above its `max` is admitted as before.

## [0.8.0] 2026-11-24

A minor release that renames what riddler answers. The presented answer, the
resolved screen and every finding now spell `elements` and `element_key` where
0.7.0 spelled `nodes` and `node_key`, so a host reading `nodes` or `node_key`
must change. A screen document may declare `schema_version` 2, which spells the
children of a screen `elements`; a version 1 document is still admitted and
resolves to the same content under the new key. The upgrading page,
`docs/upgrading/from-0-7-0.md`, and `mix riddler.upgrade` are how a host moves.

### Added

- A screen document may declare `schema_version` 2, which spells the children of a screen and of a `variant` `elements`; a version 1 document, or one declaring no version, still spells them `nodes` and is admitted, validated and resolved as before.
- `document.other_version_spelling` refuses a screen or a `variant` carrying the other version's key, `nodes` at version 2 or `elements` at version 1, with one finding naming the key; nothing under that key is read, and nothing is rewritten at admit. At version 1 the refused `elements` may hold any value, as 0.7.0 dropped it.
- `mix riddler.upgrade PATH` rewrites the screen document in one file from version 1 to version 2, in place: `schema_version` becomes `2` and the `nodes` of every screen and every `variant` becomes `elements`, every other byte as written. A version 2 document is left as it is; a file that is not JSON, a document `admit/1` answers `nil` for, a version 1 document already carrying an `elements` key and a document of another version, and a file whose edited text would not decode to the document `upgrade/1` answers, are refused with exit status 1, writing nothing.
- `Riddler.Screens.upgrade/1` makes the same rewrite on a decoded document, for a host's own migration, answering `{:ok, document}` or `{:error, :not_a_document | :other_version_spelling | :unsupported_version}`. Nothing at admit rewrites a document.

### Changed

- The presented answer `Riddler.Journey.present/3` returns carries a screen's children under `"elements"` where it carried `"nodes"`, for a document of either version; a version 1 document presents the same content under the new key. Read `screen["elements"]` where you read `screen["nodes"]`.
- The data form of a `Riddler.Finding` carries `"element_key"` where it carried `"node_key"`, the same value by the same rule; a client reads `finding["element_key"]`.
- The conformance corpus states a resolved screen's children under `elements` and every finding's element under `element_key`, for a document of either version; a runtime vendoring the corpus answers in the new spelling.
- `priv/schemas/presented-answer.schema.json` requires a screen's `elements` where it required `nodes`, and names its child definition `element` where it was `node`; `priv/schemas/finding.schema.json` requires `element_key` where it required `node_key`; `priv/schemas/screen-document.schema.json` names its child definition `element` where it was `node`, adds the version 2 definition `element_version_2`, and still types a version 1 document's `nodes`. A host validating against these schemas takes the new ones.
- `Riddler.Finding`'s field `node_key` is `element_key`, the same value by the same rule; read `finding.element_key` where you read `finding.node_key`.
- The admitted `Riddler.Screens.Document` and the resolved `Riddler.Screens.Resolved` carry a screen's and a `variant`'s children as `elements` where they carried `nodes`, for a document of either version; read or match `elements`.
- `Riddler.Screens.Type.node_t/0` is `Riddler.Screens.Type.element/0`, and `Riddler.Screens.Type.Variant` names its candidates `:elements` in `fields/0` and `"elements"` in the field of its own findings when it is called directly (`Riddler.Screens.Document.validate/1` at version 1 still answers `"nodes"`).
- A version 1 document whose screen or `variant` carries an `elements` key, which was dropped before, is refused with `document.other_version_spelling`: remove the key from the document, or write the document at version 2.
- The screen document schema types `elements` beside `nodes`, requires a screen to carry one of the two, and types `elements` on a screen and an element only where a document is read from `elements`, at version 2; a host validating documents against it before admitting them takes the new schema.
- A document at a schema version this package does not implement, written in the `elements` form, is now admitted and refused with `document.invalid_schema_version`, where 0.7.0 answered `nil` for it.

## [0.7.0] 2026-11-23

A minor release for the contract between a host and the Journeys it runs.
`Riddler.Journey.Scope` is the scope a Journey runs under,
`Riddler.Journey.Access` the behaviour a host implements to say who may see
and step a Journey with the one pure check a renderer asks, and
`Riddler.Journey.Host` the behaviour for a host's own loop.
`Riddler.Journey.present/3` carries a progress the host supplies on a
screen answer. Every change is an addition: a host that implements neither
behaviour and passes no progress sees every 0.6.0 answer unchanged.

### Added

- `Riddler.Journey.Host`, the behaviour for a host's own loop, so that a renderer drives any host through the same four callbacks: `start/2` answers `{:ok, journey, answer}`, `present/1` answers `{:ok, scope, answer}`, and `submit/2` and `back/2` answer `{:ok, answer}` or `{:error, findings}`, each answer being what `Riddler.Journey.present/3` answers, and every one of the four may answer `{:error, :no_such_journey}`, the refusal `Riddler.Journey.Access.check/4` gives; this package calls none of them and steps nothing, and a host that does not implement it sees every existing answer unchanged.
- `Riddler.Journey.Access`, the behaviour a host implements to say who may see and step a Journey - `member?/2`, `scopes/1` and an optional `allowed?/3` per operation (`:present`, `:submit`, `:back`) - with `check/4`, the one pure check a renderer asks, answering `:ok` or `{:error, :no_such_journey}`, the same refusal for a Journey that is not the actor's as for one that does not exist, and `check_kind/2`, answering `:ok` when a scope's kind is the kind the host's Path record names, byte for byte, and `{:error, :wrong_scope_kind}` otherwise; a host that does not implement it sees every existing answer unchanged, and the conformance corpus's new `journey.check` and `journey.check_kind` capabilities state what both checks answer.
- `Riddler.Journey.Scope`, the scope a Journey runs under: `new/2` answers `{:ok, %Scope{kind: kind, id: id}}` for two strings of at least one byte and `{:error, :invalid_scope}` otherwise, `to_data/1` gives the data form a host keeps, `%{"kind" => kind, "id" => id}`, and `from_data/1` reads that form back, refusing anything else, a struct included; neither string is read for what it means, and the conformance corpus's new `journey.from_data` capability states what the data form and the values near it read back to.
- `Riddler.Journey.present/3` reads a `"progress"` screen option, a map of `"step"` and `"of"`, each an integer of at least 1 with `"step"` not above `"of"`, and carries it beside `"moves"` on the screen answer as `%{"step" => n, "of" => m}`; a malformed one answers `{:error, :unknown_status}`, and a host that passes no `"progress"` sees every answer unchanged. The presented answer schema admits the optional `progress` object, and the conformance corpus's `journey.present` cases state both.

## [0.6.0] 2026-11-20

A minor release for the back request and for a button's outcome.
`Riddler.Journey.decode_submit/1` decodes what a client sends when the
visitor goes back, `{"screen" => key, "back" => true}`, as its own shape,
where 0.5.0 answered it a finding, and the submit schema and the corpus
describe it. A document whose button carries an `outcome` that is not a
string, which 0.5.0 accepted, is now refused with
`document.invalid_outcome`.

### Changed

- `Riddler.Journey.decode_submit/1` decodes a back request, a map with no `"outcome"` whose `"back"` is `true`, to `{:ok, %{"screen" => key, "back" => true}}`, dropping every other key it carries, `"responses"` included, where 0.5.0 answered it a `submit.missing_field` finding on `"outcome"`; a missing or non-string `"screen"` beside it is the one `submit.missing_field` or `submit.invalid_field` finding. A map carrying `"outcome"` is a submit whatever its `"back"` holds, and a `"back"` that is not `true` leaves the map a submit, both decoded as in 0.5.0.
- `priv/schemas/submit.schema.json` describes the back request beside the submit as a second shape, `"screen"` a string and `"back"` the constant `true` with no `"outcome"`, and the conformance corpus's `journey.decode_submit` cases state what the back request and the shapes near it decode to.
- `Riddler.Screens.Document.validate/1` refuses a button whose `outcome` is there and is not a string, `null` included, with a new `document.invalid_outcome` finding (its `field` `"outcome"`, its `node_key` the button's key), where 0.5.0 accepted the document; write each button's `outcome` as a string. A button with no `outcome` is still `document.missing_field` only, and the conformance corpus's `screens.admit` cases state the refusal.

## [0.5.0] 2026-11-18

A minor release for the answer a client renders and posts back, for a secret
question, and for the fields a question carries. `Riddler.Journey.present/3`
admits a waiting reason and retry hint, a done result and screen opts, and
every screen answer lists its allowed `moves`;
`Riddler.Journey.decode_submit/1` checks what a client sends back, and the
presented answer, the submit and a finding each have a JSON Schema exported
with the corpus. A `secret_question` is presented as held and never echoed,
and `Riddler.Screens.seal_secrets/4` seals its response through the host's
sealer. A question carries `value` from a held response, a `prefill` or a
`default`, a `help` template and author `messages`, and a choice question may
read its options from `context`. A document that carries two buttons one
screen shows together with the same `outcome`, or a malformed `default`,
`prefill`, `help`, `messages` or `answer_options_from` that 0.4.0 dropped, is
now refused, and every finding carries `author_message`.

### Added

- A `text_question`, `choice_question`, `boolean_question` or `secret_question` takes `messages`, an object mapping a finding code its type raises on a response to a plain string its author shows for it; the resolved and presented question carries it as written, and `priv/schemas/presented-answer.schema.json` types it as an optional object of strings on all four question types.
- `Riddler.Finding` gains `author_message`, a string or `nil`: `Riddler.Screens.validate_screen/3` and `/4` set it on a finding raised on a question's response whose code that question's `messages` keys, and leave `message` this package's own sentence. Every other finding carries `nil`, and the finding's data form carries the key on every finding.
- `priv/schemas/finding.schema.json` names `author_message`, a string or null, as a required sixth key.
- A resolved or presented `secret_question` node carries `held`, `true` where the root holds the sealed form for it and `false` otherwise, and never the plaintext, the sealed string or a `value`; `Riddler.Screens.resolve/2`, `Riddler.Screens.resolve_screen/3` and `Riddler.Journey.present/3` all answer it, and `priv/schemas/presented-answer.schema.json` enumerates the type, requiring `held` and refusing `value`.
- `Riddler.Journey.present/3` admits `{:done, result}` and answers the done state with `"result"` beside it, the host's map carried whole in the answer's data form; a `result` that is not a map, a struct included, answers `{:error, :unknown_status}`, and `:done` answers as before.
- The conformance corpus's `journey.present` cases state what a done status with a result answers, its refusals included.
- `Riddler.Journey.present/3` admits `{:screen, key, opts}`, where `opts` is a string-keyed map whose `"back"`, where present, is a boolean; `{:screen, key, %{}}` answers exactly what `{:screen, key}` answers, and an `opts` that is not a map, a struct included, or whose `"back"` is not a boolean answers `{:error, :unknown_status}`.
- The conformance corpus's `journey.present` cases state what a screen status with opts answers, its refusals included, and its `screens.admit` cases state the new refusal of a repeated outcome and its variant exception.
- `Riddler.Screens.seal_secrets/4` takes a document, a screen key, the responses and the host's sealer, a function answering `{:ok, string}` or `{:error, reason}`, and replaces each plaintext response to the screen's secret questions with the sealed form `{"sealed": string}`, leaving every other response untouched; it refuses a wrong shape with `response.invalid_shape`, a plaintext to another screen's secret question with `response.unsealed_secret`, and a sealer answer that is not a sealed string with `response.seal_failed`, and no finding carries the plaintext or the sealer's reason.
- The conformance corpus gains the capability `screens.seal_secrets`, with its cases in `corpus/screens/seal_secrets.json` and the fixed test sealer every runtime supplies described in the corpus case schema.
- A `text_question`, `choice_question` or `boolean_question` takes `help`, a line of guidance shown beside the question and a template like `label`: `Riddler.Screens.resolve/2`, `Riddler.Screens.resolve_screen/3` and `Riddler.Journey.present/3` render it, report a variable the root does not carry in `missing_variables` under the question's key, and `priv/schemas/presented-answer.schema.json` types it as an optional string on all four question types.
- A `choice_question` takes `answer_options_from`, a path under `context` such as `"context.branches"`, in place of `answer_options`: `Riddler.Screens.resolve/2`, `Riddler.Screens.resolve_screen/3` and `Riddler.Journey.present/3` read the question's options from the root's `"context"` at that path, a list of objects each carrying a key-shaped `"value"` and a string `"label"`, no value twice, and carry them as `answer_options`, each its value and its label as the host gave them and not rendered as a template. A path that reaches no such list resolves the question with no options and is reported in `missing_variables`, its `variable` the path as written; an empty list is no options and is not reported.
- `Riddler.Screens.validate_screen/3` and `/4` check a response to such a question against the options the root's `"context"` holds when they are called, so a value the context no longer offers is `response.not_an_option`.
- `Riddler.Screens.Document.validate/1` refuses a choice question carrying both `answer_options` and `answer_options_from` as `document.conflicting_options`, an `answer_options_from` that is not a dotted path of key-shaped segments under `context` as `document.invalid_context_path` with `field` `"answer_options_from"`, and any `default` on a choice question that reads its options from context as `document.invalid_default`. A choice question carrying neither is still `document.missing_field` on `answer_options`.
- `priv/schemas/presented-answer.schema.json` refuses `answer_options_from` on a presented choice question and describes its `answer_options` as either the document's options or the options read from context, possibly none.
- `mix riddler.corpus` exports the presented answer, submit and finding
  schemas beside the screen document and corpus case schemas, so a runtime in
  another language vendors every schema the corpus cases are written against.
- `Riddler.Journey.decode_submit/1` checks the shape of a submit a client sends back (`"screen"` and `"outcome"` strings, `"responses"` an object) and answers `{:ok, submit}` with exactly those three keys, or `{:error, findings}` coded `submit.not_an_object`, `submit.missing_field` or `submit.invalid_field`, one per defect; it never raises on a value a client can send.
- `priv/schemas/submit.schema.json` and `priv/schemas/finding.schema.json`, JSON Schemas (draft 7) for the submit and for a finding as a host sends it to a client, every one of its keys present.
- The conformance corpus gains the capability `journey.decode_submit`, with its cases in `corpus/journey/decode_submit.json`.
- `priv/schemas/presented-answer.schema.json`, a JSON Schema (draft 7) for what `Riddler.Journey.present/3` returns inside `{:ok, ...}`, so a client can check an answer and generate its node types from it: the three states, the screen with its nodes typed for `heading`, `text`, `text_question`, `choice_question`, `boolean_question`, `secret_question` and `button`, and `moves`, `reason`, `retry_after_ms` and `result` optional on their states; a node of any other type still validates.
- `Riddler.Journey.present/3` admits `{:waiting, info}` and answers the waiting state with `"reason"` (a string) and `"retry_after_ms"` (a non-negative integer) beside it, each only where `info` carries it; an `info` that is not a map, or carries either key with the wrong type, answers `{:error, :unknown_status}`.
- The conformance corpus's `journey.present` cases state what a waiting status with info answers, its refusals included.
- A `secret_question` node type, for a response such as a PIN that is never echoed: it carries `key`, `label`, `required` and a `help` template, and a document giving it a `default` or a `prefill` is refused with `document.secret_initial_value`.
- A document whose template, condition or button `writes` reads a secret question's response is refused with `document.secret_reference`; a document carrying no secret question is admitted as before.
- Resolution removes every secret question's response from the root a condition or a template reads, so a document no one validated renders the empty string for it and reports the condition as undecidable.
- `Riddler.Screens.validate_screen/3` and `/4` check a secret question on the plaintext the visitor typed: nothing answered is `response.required` where it is required, the sealed form `{"sealed": string}` is a held value that satisfies `required`, and any other shape is `response.invalid_shape`; no finding carries the response.

### Changed

- Every finding now carries `author_message`, `nil` (`null` in its data form) when nothing sets it, so the data form of a finding has six keys where 0.4.0 gave five. `priv/schemas/finding.schema.json`, new in this release, requires all six, so a finding encoded by 0.4.0, which carries no `author_message`, does not validate against it; a client validating findings with this schema reads them from this release on.
- A `messages` on a question, which 0.4.0 admitted and dropped, is now kept, carried on the resolved and presented question, and checked: `Riddler.Screens.Document.validate/1` refuses one that is not an object, or holds a value that is not a string, as `document.invalid_messages`, and a key that is not a code the question's type raises on a response as `document.unknown_message_code`. Fix such a document by correcting the messages or removing them.
- Every screen answer of `Riddler.Journey.present/3` carries `"moves"` beside `"screen"`: `{"outcomes": [...], "back": boolean}`, the outcome of each shown button in document order and `back` true only where the host passed `"back" => true` in the screen opts. A client reads what it may submit from `"moves"` rather than from the nodes; the existing `journey.present` screen cases in the corpus are restated with it, and the presented answer schema now requires it on a screen state.
- `Riddler.Screens.Document.validate/1` refuses a document in which two buttons that one screen can show together raise the same `outcome`, with the new finding `document.duplicate_outcome` on the later button (`field` `"outcome"`); buttons in different candidates of one variant are never shown together and are not compared. A document that was accepted before and has two such buttons is now refused: give each button its own outcome, or put the buttons in different candidates of a variant.
- A `help` on a text, choice or boolean question, which 0.4.0 admitted and dropped, is now kept and rendered, and `Riddler.Screens.Document.validate/1` refuses one that is not a string or holds a construct outside the template subset as `document.invalid_template`. Fix such a document by correcting the help or removing it.
- An `answer_options_from` on a choice question, which 0.4.0 admitted and dropped, is now read. A question carrying it and no `answer_options`, which 0.4.0 refused as `document.missing_field`, is now admitted and takes its options from context. A question carrying both, which 0.4.0 resolved from its `answer_options`, is now refused as `document.conflicting_options`: remove one of the two. A question whose `answer_options_from` is not a path under `context`, or that carries one and a `default`, is now refused: correct the path, or remove the default.
- A resolved or presented `text_question`, `choice_question` or `boolean_question` node carries `value`: the response the root holds for it, as written, else the value its new `prefill` path reads from `context`, else its new `default`, each of those two only where it is of the question's response shape (and, on a choice question, among its options); a node none of them yields one for carries no `value`, and a resolved node never carries `default` or `prefill`. A host that resolves a screen whose root already holds responses now sees them as `value` on `Riddler.Screens.resolve/2`, `Riddler.Screens.resolve_screen/3` and `Riddler.Journey.present/3`. `value` is not a response: `validate_screen/3,4` still reads only the responses the root holds.
- A `default` or `prefill` on a text, choice or boolean question, which 0.4.0 admitted and dropped, is now read, and `Riddler.Screens.Document.validate/1` refuses one that is malformed: `document.invalid_default` for a default not of the question's response shape or naming a value none of its options carries, `document.invalid_context_path` for a prefill that is not a dotted path of key-shaped segments under `context`. Fix such a document by correcting the field or removing it.

## [0.4.0] 2026-10-20

A minor release for questions that ask a visitor to choose, for presenting a
Journey as data, and for the template subset's refusals. A screen document may
carry `choice_question` and `boolean_question` nodes, and
`Riddler.Screens.validate_screen/3` and `/4` check a response to either.
`Riddler.Journey` presents the status a host passes as a screen, waiting or
done, and replaces a root's `context` whole. The template subset reports the
refusals a tag the parser does not know used to hide, refuses a misplaced
keyword as itself, and refuses a tag carrying text it throws away. A
`schema_version` written as `1.0` reads as version 1, a `metadata` written as
`null` is not a document, and the `response.undecidable` message says what the
evaluator answered.

### Added

- A screen document may carry a `choice_question` node, which asks a visitor to pick one option or several (`select` of `"one"` or `"many"`) from `answer_options`, each option a `value` in the key shape and a `label` template, with an optional `style` hint, `required`, and `min_selections` and `max_selections` under `"many"`; a document using it was refused `document.unknown_type` before, and no document admitted before changes its answer.
- A screen document may carry a `boolean_question` node, a lone checkbox or toggle with a `label` template and an optional `required`; a document using it was refused `document.unknown_type` before.
- `Riddler.Screens.Document.validate/1` refuses a choice question's defects with five new codes, each naming the question's key: `document.invalid_select`, `document.empty_answer_options`, `document.invalid_option`, `document.duplicate_option_value` and `document.invalid_selection_bounds`; an option label outside the template subset is `document.invalid_template`, and `document.invalid_style` now covers a choice question's `style`; the `document.unknown_type` message, which lists the types this version knows, now also names `choice_question` and `boolean_question`.
- `Riddler.Screens.Document.admit/1` and the document schema refuse a choice question whose `answer_options` is not a list of objects with string `value` and `label` fields, as for every field the schema types; on any other node `answer_options` is still dropped whatever it holds.
- `Riddler.Screens.resolve/2` and `resolve_screen/3` render each choice question option's `label` against the root, reporting a missing variable under the question's key, and leave each `value` as written; a selection bound written with no fractional part is admitted and resolved as its integer.
- `Riddler.Screens.validate_screen/3` and `validate_screen/4` check a response to a `choice_question` and a `boolean_question` whatever the question declares, with at most one finding per question naming its key: nothing selected on a required question is `response.required`, a response not of the shape the type fixes (one string under `select: "one"`, a list of different strings under `"many"`, `true` or `false` for a boolean question) is the new `response.invalid_shape`, a required boolean question answered `false` is `response.required`, a value no option carries is the new `response.not_an_option`, and under `"many"` a count outside `min_selections` or `max_selections` is `response.out_of_range`; a `format` on either type is never applied to its response, and no answer for any other node type changes.
- `Riddler.Journey.present/3` presents the status a host passes - `{:screen, key}`, `:waiting` or `:done` - as a string-keyed map whose `"state"` is `"screen"`, `"waiting"` or `"done"`, a screen carrying its resolved nodes and diagnostics, and `Riddler.Journey.put_context/2` replaces a root's `"context"` whole with the responses untouched; the corpus holds both as `journey.present` and `journey.put_context`.

### Changed

- `Riddler.Screens.Document.admit/1` reads a `schema_version` written with no fractional part as its integer, so `validate/1` accepts a document declaring `1.0` where it refused it with `document.invalid_schema_version`, and `Riddler.Screens.resolve/2` carries `1` onto the resolved document; a `schema_version` with a fractional part is still not a document.
- `Riddler.Template.compile/1` reports every refusal the parser used to hide when a template holds a tag the parser does not know: a branch or closing keyword written where no block of its own is open is refused as itself beside every other refusal, the closing tag of a block the author opened is no longer refused (outside the parts of a block the parser throws away, such as what stands before a `case` tag's first `when`), a tag such as `include` no longer hides a refused tag, filter or liquid tag beside it, and a liquid tag holding such a tag now reports the liquid tag and the tags inside it where it reported a parse error, so a host that matched on the old findings should match on the new list.
- A template whose tag carries text after its name that the tag does not read (a string on an `endif`, a word on an `else`, `endunless`, `endfor`, `endcapture` or `endraw`, a note on a `comment` opener or an `endcomment`) is refused with `template.trailing_text_not_allowed` naming that tag, where it compiled before; delete the text, or move a note into the comment's body.
- The `message` of a `response.undecidable` finding for a condition that compiles now says what the evaluator answered: a name the root does not carry, a value that is not true or false, or a condition that fails to evaluate; where the answer does not tell a missing key from an operand of the wrong type it says only that the condition could not be decided. The `code`, `field`, `node_key` and `position` are unchanged, so a host that matches on the code reads what it read before; a host that matched the old sentence "could not be decided against the root this screen was validated with" matches the code instead.

### Fixed

- `Riddler.Screens.Document.admit/1` answers `nil` for a document whose `metadata` is written as `null`, as it does for any other value that is not an object, because the document schema types `metadata` as an object; a document that leaves `metadata` out is admitted exactly as before. A host that wrote `"metadata": null` writes an object, or leaves `metadata` out.

## [0.3.1] 2026-10-05

A documentation release. The code and the behavior of the package are the
same as in 0.3.0; what changes is what a reader finds on hexdocs, on hex.pm and
in the README. Documentation takes no `changelog.d` fragment, so this section
is written by hand.

### Added

- An explanation page, "What Riddler is for: elements, templates and
  conditions", at `docs/explanation/what-riddler-is-for.md`. It is published on
  hexdocs and ships in the package, because the README links it by a relative
  path.

### Changed

- The hexdocs sidebar groups pages by the kind of page they are. The README
  and this changelog stay ungrouped at the top, and the explanation page sits
  under Explanation.
- The decision records under `docs/adr/` are no longer published as hexdocs
  pages. They are a record for contributors, and the README links them on
  GitHub.
- The README is rewritten as an introduction: what the package is, why it
  exists, installation, one worked example, and a Documentation section that
  maps the pages under Learn, Do, Look up and Understand.

## [0.3.0] 2026-09-19

The conformance release after 0.2.0, and the first tag a runtime written in
another language can vendor the conformance corpus from. The corpus capability
`screens.validate_responses` is `screens.validate_screen`, and
`mix riddler.corpus` no longer reads `RIDDLER_SPEC_PATH` or defaults to
`../riddler_spec`: it refuses to run without `--to`. The template subset
refuses `{% liquid %}` wherever the parser reads one; 0.2.0 admitted it in some
spellings after a `raw` or `comment` marker, a conformance gap: a template this
runtime admitted in a spelling a runtime implementing the subset need not
accept. `Riddler.Screens.Document.admit/1` answers `nil` for field values and a
`nodes` the published document schema already refused, and the
`document.invalid_condition` and `response.undecidable` findings carry a source
position in `position` where there is one.

### Added

- The conformance corpus states that a refused tag inside an `if` block is
  the one finding, and that the closing tag ending the block is not refused;
  this package already answered that way.
- The conformance corpus states that a `when` operand the root does not carry
  is reported in both render modes: lenient mode renders the branch that holds
  and names the operand, and strict mode returns it as an error; this package
  already answered that way.

### Changed

- **Breaking:** the conformance corpus capability `screens.validate_responses`
  is now `screens.validate_screen`, and its cases moved from
  `corpus/screens/validate_responses.json` to
  `corpus/screens/validate_screen.json`. The capability was named for a
  function this package removed; it now names the one it calls. Nothing else
  about the cases changed and every case answers what it answered before. A
  runtime held to this corpus should dispatch on the new string and read the
  renamed file: the old string is an unknown capability, not an alias.
- The `document.invalid_condition` finding carries the source position its own
  message names, in `position`, for a condition the parser refused and located.
  A condition that never reached the parser - one that is not a string - still
  carries none, and its sentence still names none. The code, field, node key
  and message are unchanged, so a host switching on any of them needs no edit;
  a host reading `position` to point an author at the condition no longer has
  to parse that sentence for the line and the column.
- The `response.undecidable` finding now says which of three things left the
  condition undecided - the root could not decide it, it is not valid
  predicator, or it is not a string - and carries the source position the
  compiler or the evaluator gave for it in `position` and in the message,
  where there is one. The code, field and node key are unchanged, so a host
  switching on the code needs no edit; a host asserting on the message text
  reads a new sentence.

### Removed

- `mix riddler.corpus` no longer reads the `RIDDLER_SPEC_PATH` environment
  variable. Pass the export directory as `--to PATH` instead.
- `mix riddler.corpus` no longer defaults to `../riddler_spec`, and it refuses
  to run without `--to`, `--check` included. Pass `--to PATH` naming the
  directory to export into, or the directory holding the copy to compare.

### Fixed

- The characters of an excluded tag written as a bracket subscript, as in
  `{{ responses["{% liquid %}"] }}`, render as text instead of being refused,
  matching what the same characters in an ordinary string literal already did.
- A tag or filter outside the template subset written inside an `elsif` body or
  a `case` branch body is refused, where it compiled before.
- A variable guarded by `default` inside an `elsif` body or a `case` branch
  body is missing in neither render mode, as it already was everywhere else.
- `Riddler.Screens.Document.admit/1` answers `nil` for a document whose `id`,
  `kind`, screen `key` or `title`, or node `key`, `type` or `condition` is
  there and is not a string, `null` included, or whose `schema_version` is
  there and is not an integer. The published document schema already refused
  every one of them; 0.2.0 admitted them. Write each of those fields as a
  string, and `schema_version` as an integer, or leave it out.
- `document.invalid_id` and `document.invalid_title` are no longer raised: the
  only values that raised them are not a document.
- A finding `Riddler.Screens.validate_screen/3` and `/4` raise carries a
  `node_key` that is a string or `nil`, as document validation's already did;
  a node keyed with anything else put that raw value on the finding before,
  which a host indexing findings by that field cannot look a node up by. Give
  every node a string `key`, which `Riddler.Screens.Document.validate/1`
  already asks for as `document.invalid_key`.
- `{% liquid %}`, which the template subset excludes as an alternate spelling
  for tags it already admits, is refused where a template printed the
  characters of a `raw` or `comment` block's markers around it - from a string
  literal or from a bracket subscript - and so hid it from the check.
- `Riddler.Screens.Document.admit/1` answers `nil` for a document carrying a
  `nodes` that is not a list of nodes on a node whose type reads none - every
  type but `variant`, and a type the package does not know. The published
  document schema already refused it; 0.2.0 admitted it and said nothing.
  Remove that `nodes`, or write it as a list of nodes, which is admitted and
  ignored.
- Response validation reports a screen's findings where a button carrying no
  key declared `validates` as `false` and the call named no pressed button; it
  answered `:ok` with every finding silenced before. Give every button in the
  document a `key`, which `Riddler.Screens.Document.validate/1` already asks
  for as `document.invalid_key`.
- `{% liquid %}`, which the template subset excludes as an alternate spelling
  for tags it already admits, is refused wherever the parser reads one. In
  0.2.0 a liquid tag holding only admitted tags compiled after a `raw` or
  `comment` marker written in a string that an `endif`, `else`, `endfor`,
  `comment` or `endcomment` tag discards, after a comment whose opener carried
  trailing text, or after a `raw` or `comment` block whose closer carried
  trailing text. That was a conformance gap: a template this runtime admitted
  in a spelling a runtime implementing the subset need not accept.
- The characters of a liquid tag inside a `raw` or `comment` block are text
  where the block's opener or closer carries trailing text, as they are
  everywhere else inside such a block; 0.2.0 refused the template.

## [0.2.0] 2026-09-18

The residue wave after the first release. `Riddler.Screens.validate_responses/3`
and `/4` give way to `Riddler.Screens.validate_screen/3` and `/4`, which validate
against the same root the host resolved the screen with, and
`Riddler.Screens.resolve_screen/3` answers its diagnostics alongside the screen.
A condition the root cannot decide is a finding rather than a silent pass, and a
button that declares it validates nothing is unaffected. A `pattern` the format
cannot compile is refused against the document before a visitor arrives, the
document schema is emitted as `schemas/screen-document.schema.json` and the
schemas ship in the package, and the emitted corpus header names no version, so
an emitted corpus is byte-identical across releases. A finding carries the
position in the source it refused, and a template the parser refuses without
saying where answers a finding rather than raising.

### Added

- A finding carries `:position`, the `%{line: line, column: column}` in the
  source it refused, so an editor can point at a refused template construct
  without parsing the message. A template refusal sets it, and a
  `document.invalid_template` finding carries the position of the template
  refusal it wraps; every other finding leaves it `nil`. The message goes on
  naming the position in its own words wherever there is one.
- `Riddler.Screens.validate_screen/3` and `/4` validate against the root the
  host resolved with, so a required question a `context` condition showed the
  visitor is one the visitor can fail, where the removed pair resolved against
  an empty `context` and let the blank through.
- The JSON schemas ship in the package, so a host that validates a document
  against one at runtime can read it from
  `Application.app_dir(:riddler, "priv/schemas")` instead of vendoring a copy.

### Changed

- **Breaking:** `Riddler.Screens.resolve_screen/3` answers
  `{:ok, screen, diagnostics}` where it answered `{:ok, screen}`; match on the
  three-element tuple and read `missing_variables` and `undecidable_conditions`
  from `diagnostics`, which is the shape `resolve/2` already carries on a
  resolved document, narrowed to the one screen. A caller that only wants the
  screen matches `{:ok, screen, _diagnostics}`. `{:error, :no_such_screen}` is
  unchanged, and so is every other function in the module.
- **Breaking:** `Riddler.Screens.validate_screen/3` and `/4` answer
  `{:error, [%Riddler.Finding{code: "response.undecidable"}]}` where they
  answered `:ok` for a screen carrying a condition the root could not decide;
  the finding names the node in `node_key` and `"condition"` in `field`. A
  button declaring `validates` as `false` is unaffected and still answers `:ok`
  without running a check. Carry in the root every `context` and
  `responses` key the document's conditions read, giving a key the visitor has
  not answered yet its blank value rather than leaving it out, or change the
  condition to one that decides against a root without it.
- A question that asks for the `pattern` format and declares a `pattern` that
  format cannot compile is now a finding against the document,
  `document.invalid_pattern` from `Riddler.Screens.Document.validate/1`,
  raised before a visitor arrives. Response validation no longer reports it:
  the defect is in the document, and nothing a visitor could type would
  satisfy such a pattern. This is breaking for a host that matched the old
  `response.format` finding with the field `pattern` on submission for such a
  question - read `document.invalid_pattern` from document validation instead,
  and correct the expression in that question. A `pattern` on a question that
  asks for another format, or for none, is unchanged: it is a field nothing
  consults, and it carries no finding at either layer whatever it says. A
  question naming the `pattern` format and declaring no pattern at all is
  unchanged too and still answers `response.format` with the field `pattern`,
  under new wording that names the missing pattern rather than calling it
  unusable.
- The document schema is emitted as `schemas/screen-document.schema.json`;
  point a consumer that reads the schema by its old path at the new one.
- The `generated_by` header `mix riddler.corpus` writes into each emitted case
  file names the source file and no version, so an emitted corpus is
  byte-identical across releases; re-emit once to pick up the new header, and
  point anything that parsed a version out of that string at the request that
  carried the emit instead.
- `Riddler.Screens.Document.validate/1` reports the envelope and boolean
  shapes the screen document record states, each only where the document
  carries the field: `document.invalid_schema_version` for a `schema_version`
  other than 1, `document.invalid_id` for an `id` that is not a string,
  `document.invalid_title` for a screen `title` that is not a string,
  `document.invalid_required` for a question's `required` that is not a
  boolean, and `document.invalid_validates` and `document.invalid_style` for a
  button's `validates` that is not a boolean and `style` that is not a string.
  A document that carried one of these off-shape validated clean before and
  now carries a finding; correct the field in the document, or omit it, since
  an absent field is unchanged and still raises nothing.

### Removed

- **Breaking:** `Riddler.Screens.validate_responses/3` and `/4` are gone; call
  `Riddler.Screens.validate_screen/3` or `/4` with the same root you resolved
  the screen with, moving the responses map you used to pass into that root
  under `"responses"`.

### Fixed

- A variable used only in the condition of an `unless` is no longer reported
  as missing, in either render mode, which is what an `if` condition already
  did.
- `Riddler.Template.compile/1` and `Riddler.Screens.Document.validate/1` answer
  findings rather than raising for a template the parser refuses without saying
  where, such as `{% render %}` or `{% assign e %}`; the finding carries the
  `template.parse_error` code, no position, and a message that names no place.
- `Riddler.Screens.Document.validate/1` tells an author that a node or screen
  key is not a string instead of telling them there is no key: a key of the
  wrong form keeps `document.invalid_key` and now carries a message naming the
  key that was written, distinct from the message for a key that is absent. A
  host matching on the message rather than on the code sees the new wording.
- A finding's `node_key` is always a string or `nil`, as `Riddler.Finding`'s
  typespec has always said. A node whose key was not a string used to put that
  key on every other finding about the node; those findings now carry `nil`,
  the same as a node that declares no key at all, and the key is named in the
  message. A host indexing findings by `node_key` no longer has to expect a
  value it cannot look a node up by.
- A template that prints the characters of a `{% liquid %}` opener from a
  string literal compiles and renders them, instead of being refused as though
  it held the tag.

## [0.1.0] 2026-09-14

The first release. Riddler is a dynamic content runtime: a host authors content
as JSON documents - screens now; emails, images and feature flags forthcoming -
and Riddler resolves each against a visitor's context, while the host renders,
sends or serves what comes back. A document is admitted and validated on its
own, resolved against a host's context and a visitor's responses into the nodes
that visitor is shown, its templates compiled and rendered against the subset,
and the responses it collects validated against the screen they were shown. The
conformance corpus is authored here and emitted into riddler_spec so a second
implementation runs the same cases.

### Added

- `Riddler.Template.compile/1` accepts a template only when every tag and
  filter in it is inside the template subset, reporting one `Riddler.Finding`
  per refused construct rather than the first.
- `Riddler.Template.render/3` renders a compiled template as text in lenient
  or strict mode, returning the paths that were missing in lenient and an
  error carrying them in strict.
- A screen document is admitted from decoded JSON and validated on its own,
  with every reason it is refused reported at once: unknown node types,
  duplicate or misshapen keys, missing fields, heading levels out of range,
  conditions that do not parse, templates outside the subset, malformed
  writes, unknown formats, and variants that are empty or bury a default.
- A visitor's responses are validated against the screen they were shown:
  `required`, the `email`, `phone`, `pattern`, `integer` and `number` formats,
  and `min` and `max` on the numeric ones, with a question a condition hid
  unable to fail and a button declaring `validates` false able to submit
  without any check at all. A question may now carry `pattern`, `min` and
  `max` beside its `format`.
- A screen document resolves against a host's context and a visitor's
  responses into the nodes that visitor is shown, with hidden nodes absent,
  every container collapsed to its winner, every template rendered, and what
  could not be decided reported rather than refused.
- `mix riddler.corpus` emits the conformance corpus and the JSON schemas into a
  riddler_spec checkout, byte-stable and with a `generated_by` header naming the
  version and the source file, refusing to emit a corpus this implementation
  does not satisfy; `--check` reports drift instead of writing.
- A document's envelope carries `kind`, the content kind it belongs to. It is
  an optional string and it defaults to `screens`, so a document that names
  none is a screen document; the decided kind is carried through to the
  resolved document, and a kind this package has no runtime for is a
  `document.unknown_kind` finding naming the value.

### Changed

- The screens kind is named after the kind rather than after the nodes inside
  a screen: `Riddler.Elements` and everything under it is now
  `Riddler.Screens`, and the corpus capabilities `elements.admit`,
  `elements.resolve` and `elements.validate_responses` are now `screens.admit`,
  `screens.resolve` and `screens.validate_responses`, emitted from
  `corpus/screens/`. No `Riddler.Elements` name and no `elements.*` capability
  survives this release. `templates.render` is unchanged.
