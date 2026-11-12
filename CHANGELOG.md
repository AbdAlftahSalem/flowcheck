## 0.3.0

- Dark mode and locale (RTL) variants in `check`: `"themes": ["dark"]`, `"locales": ["ar"]`.
- Baseline screenshots: `"baseline": true`, `visual_change` warning with a red diff picture, `--update-baseline`.
- Fake QR scanner on the test device; a plugin missing on the test device is a note, not a warning.
- Explore: each button's requests are counted on their own; a filter or toggle on the same page no longer stops it.
- Network table: when each request was sent in the step, and its query string.
- Package tests (`flutter test`): 32 tests.

## 0.2.0

- 24 actions, explore, size and font-scale matrix, tap ring video, HTML/JSON/JUnit reports, include files, variables, JSON schema, CLI (run, init, validate, schema).

## 0.1.0

- First version: tap, enter_text, expect, check.
