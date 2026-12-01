### Fixed

- An element's or a screen's `key`, and a check's `code`, that ends in a newline is refused at admit, as `document.invalid_key` and `document.invalid_check` respectively, as any other key or code out of its shape is. riddler 0.9.0 and earlier admitted such a key (and 0.9.0 such a code) and carried it as written, newline included. A document carrying one is now refused: remove the trailing newline from the key or the code. The authoring schema's key and code patterns refuse it too.
