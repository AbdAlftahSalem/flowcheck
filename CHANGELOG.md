## Unreleased

- **Fix**: an overflow now names the widget that caused it (`Row`, `Column`) in the report. It used to come out as "The", the first word of the hint Flutter prints under the error.
- **Strict flow files**: a key flowcheck does not know is now an error with a suggestion (`"timout_ms"` -> did you mean `"timeout_ms"`?) instead of being silently ignored, and a value of the wrong type (`"timeout_ms": "3000"`) is a readable `FormatException` instead of a raw Dart crash. This covers step keys, target objects, flow settings, `check_matrix`, `window` and `device`.
- **Icons**: `{"icon": "..."}` now accepts 50+ Material icon names (was 22, including `camera`), and an unknown name fails in `validate` with the supported list instead of waiting for a 20 s timeout.
- **CLI**: an unexpected error prints one line instead of a stack trace (`FLOWCHECK_DEBUG=1` brings the trace back).
- **Video**: reaching the frame cap (900 frames, about 2m42s per flow) now prints a line saying the rest of the run is not recorded, and the cap is documented in the README.
- **Baseline file names** are cut on whole code points, so a description with an emoji no longer produces a broken file name.
- **Locator**: without an explicit `index`, a target whose first match is hidden now uses another match that is on screen instead of timing out.
- **Docs**: the 0.3.0 note about clearing app data on every flow is corrected (it is `--clear-data`), and `network` and `set_device` are in the actions table.
- CI: GitHub Actions runs `flutter analyze` and `flutter test` on every push and pull request.
- **Docs**: the copy-paste AI setup prompt now also sets up CI/CD: a GitHub Actions workflow that runs the flows headless on every push and pull request, uploads the report, fails the job on a failed step, and keeps the test password in a secret. A new README section shows that workflow.

## 0.5.1

- Docs: the README now starts with a copy-paste prompt for AI assistants that wires flowcheck into a Flutter project end to end (dependencies, `init`, aligning the sample flow to the real UI, validate, headless run, reading the report), and points the assistant at the pub.dev page and source repo instead of guessing flow syntax. No code changes.

## 0.5.0

- **Redesigned HTML report**: gradient header with logo, status pill, device/duration meta chips and a back link to the index; stat cards plus a segmented passed/warned/failed progress bar; a sticky filter toolbar with per-status counts and text search over steps; timeline step cards with SVG status nodes, phone-framed screenshots (no more stretched cards with empty space), problem-kind badges, device/wait/visual-change chips, a collapsible run video, and dark-mode support (`prefers-color-scheme`). The index page gets overall summary stats and flow cards with progress segments. Icons are inline SVG — the web report contains no emojis (terminal output is unchanged).

## 0.4.0

- **Fix**: `explore` now finds icon-only buttons (a `FloatingActionButton` or Material button with only an icon) via their tooltip/semantics label instead of skipping them for having no text.
- **Fix**: synthetic-window screenshots on hosts whose device pixel ratio is not 1 (e.g. Windows display scaling at 300%) cropped the top-left of a scaled-up surface instead of capturing the whole screen. The default window now uses DPR 1 (unless a flow sets `window.dpr`), so captures are full-frame and consistent across machines, and README screenshots were added.
- **Offline and slow network simulation** (`network` action): `{"network": "offline"}`, `{"network": "slow", "delay_ms": 3000}`, optional `"only": "/orders"` substring filter, and `{"network": "normal"}`. Offline requests throw `SocketException` and display cleanly as `offline` in the HTML report.
- **Accessibility checks**: WCAG text contrast (`text_contrast`) and unlabeled interactive controls (`unlabeled_button`), enabled per step (`{"check": "screen", "accessibility": true}`) or flow-wide (`"accessibility": true`).
- **Interactive CLI device & emulator picker**: new `flowcheck devices` command (with `--json`) and `--pick` flag on `run` (plus automatic prompt when `-d` is omitted in an interactive terminal with multiple targets). Discovers connected phones, running emulators/simulators, desktop, web, and unlaunched emulators (deduplicated), with arrow-key (`↑`/`↓`, `j`/`k`) selection, numbered fallback for legacy consoles, and automatic launch-and-wait for unlaunched emulators.
- **Fake microphone & audio recording**: `device.audio` fixture inlining (or auto-generated silent WAV fallback) and `com.llfbandit.record/messages` stub respecting `microphone` permission.
- **Complete JSON schema (`flowcheck schema`)**: covers every v0.4 action and setting (`network`, `accessibility`, `baseline`, `window`, `loader_types`, `tappable_types`, `page_types`, `device.audio`, `check_matrix.themes`/`locales`, etc.).
- **Fixes from code review**: fixed `shared_preferences` mock to handle typed setters (`setBool`/`setInt`/`setDouble`/`setString`/`setStringList`) and `getAllWithParameters`/`clearWithParameters`; fixed ANSI column alignment in `summaryLines()`; fixed `--chain` flow numbering and report sorting before HTML/JUnit write; fixed `DeviceSim` lifecycle so startup install never leaks `FakeImagePicker`; supported Groovy single-quoted `applicationId` and guarded `adb pm clear` against non-Android targets and uninstalled apps; removed unnecessary imports.

- Every flow now runs in its own test process, so no flow sees another flow's in-memory state. On Android, pass `--clear-data` to also wipe the app's data first (`adb pm clear`), so a flow starts logged out and empty; the default keeps the installed app's data. `--chain` keeps the old continue-from-each-other behavior.
- New device `-d vm`: run headless on the Flutter tester, no emulator or phone needed (CI).
- The run view survives real phones: the `I/flutter` echo is stripped, flutter's own test chatter is filtered, each phase prints once, and step problems get one dim sub-row each.
- Headless runs fake the startup storage plugins (secure storage, shared preferences, path_provider in memory) so apps that read tokens at startup run without a device.
- Flows run in a phone-sized window on hosts with no phone screen (headless, desktop) unless they set `window`.
- Check variants restore exactly what they changed and keep the app's current language pinned for the flow. Note: apps that re-read the engine's real locale on rebuild (GetX apps without a locked locale) still flip to the host language after any re-render; put `check` steps last in a flow, or split them into their own flow.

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
