### Added

- `Riddler.Screens.validate_screen/3,4` validates every question shown inside a `group` or a `row`, its checks evaluated and its response read by its key wherever it sits, and reads a pressed button's `validates` wherever the button sits; a document with no group and no row validates as before.
- `document.duplicate_outcome` compares two buttons under one `group` or one `row`, a group that is a variant's candidate included; buttons in different arms of one `variant` stay exempt, and a document with no group and no row is refused or admitted as before.
- The `"moves"` of a screen `Riddler.Journey.present/3` answers lists the outcome of every shown button inside a `group` or a `row`, depth-first in document order; a screen with no group and no row lists its outcomes as before.
