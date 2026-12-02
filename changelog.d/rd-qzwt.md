### Added

- `Riddler.Screens.TypeSet`, a behaviour for a host's own element types: a set module answering its name (`<host>.<name>/<n>`, its owner not `riddler`), its kinds (a map from the type name a document spells to a module implementing `Riddler.Screens.Type`) and a JSON Schema fragment per kind.
- `Riddler.Screens.Document.admit/2` and `Riddler.Screens.Document.validate/2` take the host's sets under `:sets` in a keyword list: an element whose type is a kind of a passed set is admitted with the fields its module names, in a version 1 or a version 2 document, and validated by its module, as a leaf that is neither a question nor a button: an `elements`, `required` or `format` its module names is not one of its fields. With no set passed, a host's type is `document.unknown_type` as before.
- `Riddler.Screens.resolve/3` and `Riddler.Screens.resolve_screen/4` take the same `:sets`; a host's kind resolves as any leaf does, its template fields rendered and its other fields carried.
- `Riddler.Journey.present/3` reads the host's sets under `"sets"` in a screen status's options: a name in `"supports"` that is a passed set's name holds that set's kinds, and a host's kind the client's sets do not hold is never flattened away but answered with the `unsupported_elements` refusal. A `"sets"` that is not a list is `{:error, :unknown_status}`.
- A set a call cannot read raises `ArgumentError` naming the set: among them a name out of shape, a set owned by `riddler`, a kind named like a registry type, and two passed sets sharing a name or a type name. Nothing is read from application configuration, a process or a global table.

### Changed

- A `"sets"` key in a screen status's options, which riddler 0.9.0 did not read, is now read by `Riddler.Journey.present/3`: one that is not a list is `{:error, :unknown_status}`, and a list holding anything that is not a type set raises `ArgumentError`. A host that put a `"sets"` key in those options for its own use drops or renames it.
