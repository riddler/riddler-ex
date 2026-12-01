### Added

- A version 2 screen document may carry two containers that survive resolution: `group`, a titled vertical run of elements with an optional `style` hint (`card` and `plain` offered), and `row`, its elements side by side with `align` (`start`, `center`, `end`, `stretch`) and `justify` (`start`, `center`, `end`, `space_between`) hints; a version 1 document refuses both as `document.unknown_type`.
- A shown group or row is kept in the resolved screen, and in the answer `Riddler.Journey.present/3` gives, where the document wrote it, carrying its shown `elements`; one with no shown child is absent, and a hidden one hides everything under it. The presented-answer schema enumerates both, and the authoring schema takes both in a version 2 document.
- `validate/1` refuses a row that is a row's child (`document.row_in_row`), a group or row inside three or more others (`document.container_too_deep`), and a `weight` on an element that is not a row's child (`document.weight_outside_row`); an `align` or `justify` outside its set, or a row's child's `weight` that is not a number above zero, is `document.invalid_hint`. Admission carries `weight` onto a row's child alone and drops it elsewhere, as before.

### Changed

- A version 2 document that carries `weight` on an element that is not a row's child, which riddler 0.9.0 admitted with the field dropped, is now refused as `document.weight_outside_row`: remove the `weight`, or put the element in a row.
- `Riddler.Screens.upgrade/1` of a version 1 document carrying `weight`, which version 1 admits with the field dropped, gives a document refused as `document.weight_outside_row`: remove the `weight` before upgrading, or put the element in a row after.
- `Riddler.Screens.upgrade/1` of a version 1 document carrying an element of type `group` or `row`, refused there as `document.unknown_type`, gives a document refused as `document.other_version_spelling` where that element carries `nodes`, empty or not, and as `document.missing_field` (its `field` `elements`) where it carries none: rename or remove that element before upgrading.
