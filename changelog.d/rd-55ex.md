### Added

- `Riddler.Journey.present/3` reads `"supports"` in a screen status's options, the names of the sets of element types the client supports: `"riddler.screens/1"`, the eleven types riddler 0.9.0 presented, and `"riddler.screens/2"`, those and `group` and `row`. Naming no set, or an empty list, is naming `"riddler.screens/1"`; a name the package does not know adds no type; a `"supports"` that is not a list of strings is `{:error, :unknown_status}`.
- A screen answer is fitted to the supported types: handed as is where every shown element's type is supported, or with every unsupported `group` and `row` replaced by its shown children in order, a titled group's title first presented as a `heading` under the group's key at the group's depth plus one, or, where an element of another unsupported type is shown, as `%{"state" => "waiting", "reason" => "unsupported_elements"}` with no retry.
- `Riddler.Journey.fit/2` fits an answer a transport already holds to the sets a client named, over the package's own sets; fitting twice answers what fitting once does.
- `Riddler.Journey.Host` gains an optional `present/2` callback, `present(journey, opts)` with the client's `"supports"` in `opts`, for a host that fits its own answers or routes the refusal to a fallback screen of its own; a host written against the four callbacks keeps compiling and working, and a transport fits its `present/1` answer with `fit/2`.

### Changed

- A version 2 document that writes a `group` or a `row`, presented to a caller that names no set or only `"riddler.screens/1"`, is handed the flattened screen rather than the tree; name `"riddler.screens/2"` in `"supports"` to be handed the tree. A document of riddler 0.9.0's vocabulary, presented to a caller that names no set, answers exactly as riddler 0.9.0 answered it.
- A document `Riddler.Screens.Document.validate/1` refuses, whose screen shows an element of a type no named set holds (a type the registry does not know, or, to a caller that names no set, a `group` or `row` in a version 1 document), is presented as the `unsupported_elements` refusal rather than as a screen carrying that element.
