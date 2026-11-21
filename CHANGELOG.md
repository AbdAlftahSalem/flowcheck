## Unreleased

- The run's terminal output is now tidy and live: a header line, dim phase lines while the app builds and installs, a bold section per flow with one aligned row per step (green ✓, yellow ▲, red ✗, dim –), an aligned summary table, a final counts line, and a heartbeat with the elapsed time during long silent stretches, so a first Gradle build no longer looks frozen. Colors and glyphs fall back to plain ASCII where the console cannot show them (old Windows consoles, piped output). The full raw log is still in `flowcheck_report/flutter_output.log`.
- Works with Cupertino apps: startup no longer waits 60 s for a Material `Scaffold`, `CupertinoActivityIndicator` counts as a loader, `CupertinoTextField` is found by its placeholder.
- New flow setting `loader_types` for the app's own loaders (skeletons, shimmers, custom spinners).
- New `run` options `--entry <file>` (another entry file such as `lib/main_dev.dart`) and `--flavor <name>`.
- `explore` can be taught your own widgets: flow settings `tappable_types` (custom buttons) and `page_types` (custom page widgets); a `CupertinoPageScaffold` counts as a page.
- The fake device (`device`: permissions, channels, camera, location) is installed before the app's `main()` runs, so plugins used at startup are faked as well (before, only from the first step).
- New flow setting `window` (`[390, 844]` or `{"width", "height", "dpr"}`): runs the app in a phone-sized window on hosts with none (headless, desktop).
- Docs: no state-management coupling, snackbars and toasts are matched by text, install under `dev_dependencies`, mobile-first.
- `init` sample flow no longer expects a Material `SnackBar`.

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
