# flowcheck

**Write what your app should do in a JSON file. One command runs it on the real app, taps through it by itself, checks every screen, and gives you a report with screenshots and a video.**

```
dart run flowcheck run flowcheck/login.json -d emulator-5554
```

```
▶ 1 see "Sign in"                         ✅
▶ 2 type "test@example.com" into Email    ✅
▶ 3 type "••••••" into Password           ✅
▶ 4 tap "Sign in"                         ✅
▶ 5 see SnackBar                          ✅
▶ 6 check the screen (2 sizes, text ×1.3) ⚠️ clipped_text: text shortened with …: "Welcome back, Abd Alft…" @360×640
▶ 7 explore every button on this screen
    7.1 tap «Notifications»               ✅
    7.2 tap «Water»                       ❌ overflow: A RenderFlex overflowed by 14 pixels on the right.
report: flowcheck_report/index.html
```

You don't write test code. flowcheck writes the integration test for you, runs it, and brings the results back.

## Screenshots

The terminal run view:

![Terminal output of a flow run](images/terminal.png)

The example app, driven by [`example/flowcheck/camera_and_location.json`](example/flowcheck/camera_and_location.json) and [`themes_and_rtl.json`](example/flowcheck/themes_and_rtl.json):

| ![Light mode](images/app-light.png) | ![Dark mode](images/app-dark.png) | ![Arabic (RTL)](images/app-ar.png) |
|---|---|---|
| Light | Dark mode | Arabic (RTL) |

The HTML report for the same run — every step with its screenshot, the answers the fake device gave, and timings:

![HTML report](images/report.png)

---

## What it checks on every screen

| Check | What it finds | Fails the step by default |
|---|---|---|
| `overflow` | the yellow-black stripes: a Row/Column that does not fit, with the widget that caused it | yes |
| `exception` | any Flutter error thrown while the step ran | yes |
| `image_error` | an image that failed to load (404, bad data, missing asset) | yes |
| `image_missing` | an image box on screen with no picture in it | no (warning) |
| `clipped_text` | text cut at `maxLines` or shortened with `…` | no (warning) |
| `small_tap_target` | a button smaller than 40×40 (hard to press with a finger) | no (warning) |
| `slow_step` | a step that took longer than `slow_step_ms` (8 s) | no (warning) |

flowcheck reads the widget and render tree from inside the app, so it says *which* widget overflowed and *where*, not just that a picture looks wrong.

Choose what fails a run with `"fail_on": ["overflow", "exception", "clipped_text"]`.

---

## Set up with your AI assistant (copy-paste prompt)

Don't want to read the setup below? Copy this prompt into your AI assistant (ChatGPT, Claude, Cursor, Copilot…) while it's open on your Flutter project, and it will wire up flowcheck for you and add a CI job that runs the flows on every push:

```
Integrate flowcheck into this Flutter project. Follow these steps exactly:

1. Add to dev_dependencies in pubspec.yaml:
     integration_test:
       sdk: flutter
     flutter_driver:        # only needed for phones and emulators
       sdk: flutter
     flowcheck: ^0.5.1
2. Run `flutter pub get`.
3. Run `dart run flowcheck init` to generate flowcheck/login.json and the
   JSON schema. Then read lib/main.dart (and the screens it opens) and
   rewrite the sample flow so every step matches the real UI: use the exact
   visible text, field labels/hints, or widget keys from the app.
   Do not invent widget text that is not in the code.
4. Never put real passwords, tokens or personal data in flow files.
   Use ${env.VAR} placeholders and a dedicated test account.
5. Validate with: dart run flowcheck validate flowcheck/login.json
   Fix every validation error before running.
6. Run headless first:
     dart run flowcheck run flowcheck/login.json -d vm
   Only use a real device/emulator (-d <device>) if one is connected
   and authorized.
7. Open flowcheck_report/index.html. Summarize passed / failed / warnings
   per step. If a step fails because the flow file points at the wrong
   text, fix the flow file. If the app itself is broken (overflow,
   exception, broken image), do not hide it — report the step,
   the problem, and link its screenshot.
8. If anything is unclear (an action, a setting, an error message),
   read the official docs at https://pub.dev/packages/flowcheck and
   the source at https://github.com/AbdAlftahSalem/flowcheck first.
   Do not guess flow syntax — use only documented actions and fields.
9. Set up CI/CD for this project.
   - Add .github/workflows/flowcheck.yml (GitHub Actions). If this project
     is hosted on GitLab or builds on Codemagic, do the same job there
     instead and skip the GitHub file. The job runs on push and on
     pull_request and does, in this order:
       * check out the repo and set up Flutter with
         subosito/flutter-action@v2 (channel: stable, cache: true)
       * flutter pub get
       * flutter analyze --no-fatal-infos, and flutter test when the
         project has tests
       * run the flows headless: dart run flowcheck run flowcheck/ -d vm
       * upload flowcheck_report/ as an artifact with if: always(), so
         every screenshot and the run video stay available on a red run
   - The job must fail when a flow fails: flowcheck exits nonzero on a
     failed step, so do not add `|| true`, `continue-on-error`, or a
     trailing `; exit 0`.
   - Put the test account password in an Actions secret (Settings →
     Secrets and variables → Actions), pass it to the run step as an env
     variable, and keep `${env.APP_PASSWORD}` in the flow file. Never
     write the password into the workflow or the flow.
   - Add flowcheck_report/ to .gitignore.
   - Keep flowcheck_report/junit.xml: a JUnit reporter action (for
     example mikepenz/action-junit-report) or GitLab / Codemagic can list
     every step by name instead of one job.
   - CD: only if this project already deploys from CI (Play Store,
     Firebase App Distribution, a web host, Codemagic), run the flows
     before the deploy step and keep the deploy blocked when they fail.
     If there is no deploy target yet, do not invent one. Stop and ask me
     where this app deploys.
10. Push the workflow and show me the Actions run link. If it is red,
    fix what is actually wrong (the flow file or the app) and push again.
11. Show me the final summary table when you are done.
```

---

## Setup (2 minutes)

1. Add to `dev_dependencies` in your app's `pubspec.yaml`:

```yaml
dev_dependencies:
  integration_test:
    sdk: flutter
  flutter_driver:        # only needed for phones and emulators
    sdk: flutter
  flowcheck: ^0.5.1
```

2. `flutter pub get`
3. `dart run flowcheck init` creates `flowcheck/login.json` (an example) and `flowcheck/flowcheck.schema.json` (autocomplete in VS Code / Android Studio).
4. Edit the example, then run it.

flowcheck calls your `lib/main.dart`'s `main()` to start the app, exactly like a user opening it.

---

## A flow file

```json
{
  "$schema": "./flowcheck.schema.json",
  "name": "login",
  "description": "Sign in and land on the home screen",
  "vars": { "email": "test@example.com" },
  "steps": [
    { "expect": "Sign in" },
    { "enter_text": "Email", "value": "${email}" },
    { "enter_text": "Password", "value": "${env.APP_PASSWORD}" },
    { "tap": "Sign in" },
    { "expect": { "text_contains": "Welcome" }, "note": "a success message shows (match snackbars and toasts by their text)" },
    { "expect": "Home", "timeout_ms": 30000 },
    { "expect_count": { "type": "BottomNavigationBarItem" }, "count": 4 },
    { "check": "screen", "sizes": [[360, 640], [430, 932]], "text_scales": [1.3] },
    { "explore": "screen", "max": 15 }
  ]
}
```

- Each step has **one action** and optional `note` (what the report shows), `timeout_ms`, `optional: true` (a failure does not stop the flow).
- Passwords never go in the file: `${env.APP_PASSWORD}` reads the environment, and the report shows `••••••`.

### Pointing at a widget

A target is the visible text, or an object:

| You write | It finds |
|---|---|
| `"Sign in"` | the widget showing exactly that text (a button wins over a title with the same words) |
| `{"text_contains": "Sign"}` | text that contains it |
| `{"key": "login_btn"}` | `ValueKey<String>('login_btn')` |
| `{"label": "Back"}` | a semantics label or tooltip |
| `{"type": "FloatingActionButton"}` | a widget by its type |
| `{"icon": "add"}` | a Material icon by name (50+ names; an unknown one fails in `validate` and lists them) |
| `"index": 2` | the 3rd match |

Text fields are found by their **label**, **hint**, or the **text written above them**: `{"enter_text": "Email"}`.

If the widget is below the fold, flowcheck scrolls it into view by itself.

---

## All actions

| Action | Example | Does |
|---|---|---|
| `tap` | `{"tap": "Save"}` · `{"tap": {"x": 20, "y": 700}}` | tap |
| `double_tap` | `{"double_tap": {"key": "photo"}}` | double tap |
| `long_press` | `{"long_press": "Item 1"}` | long press |
| `enter_text` | `{"enter_text": "Name", "value": "Ali", "submit": true}` | type into a field |
| `clear_text` | `{"clear_text": "Name"}` | empty a field |
| `dismiss_keyboard` | `{"dismiss_keyboard": true}` | hide the keyboard |
| `expect` | `{"expect": "Saved"}` | wait until it shows |
| `expect_value` | `{"expect_value": "Email", "value": "qa@example.com"}` | wait for an exact text field value |
| `expect_gone` | `{"expect_gone": {"type": "CircularProgressIndicator"}}` | wait until it's gone |
| `expect_count` | `{"expect_count": {"type": "Card"}, "min": 1}` | count matches (`count`, `min`, `max`) |
| `wait` | `{"wait": 1500}` | wait ms |
| `wait_until` | `{"wait_until": "idle"}` | wait until no loader is on screen |
| `scroll` | `{"scroll": "down", "by": 600}` | scroll the page |
| `scroll_until` | `{"scroll_until": "Settings"}` | scroll until it shows |
| `swipe` | `{"swipe": "left"}` · `{"swipe": {"text": "Card"}, "direction": "right"}` | swipe |
| `drag` | `{"drag": "Slider", "by": [120, 0]}` | drag |
| `pull_to_refresh` | `{"pull_to_refresh": true}` | pull to refresh |
| `back` | `{"back": true}` | system back (closes dialogs too) |
| `check` | `{"check": "screen", "sizes": [[360,640]], "text_scales": [1.3]}` | check the screen now, also at other sizes and font sizes |
| `screenshot` | `{"screenshot": "cart"}` | a named screenshot |
| `explore` | `{"explore": "screen", "max": 20, "deny": ["Pay"]}` | **tap every button on this screen by itself**, check each screen it opens, come back |
| `set_device` | `{"set_device": {"permissions": {"camera": "deny"}}}` | change what the fake phone answers from here on |
| `network` | `{"network": "offline"}` · `{"network": "slow", "delay_ms": 3000}` | simulate offline / slow network for the steps that follow (see below) |
| `set` | `{"set": {"farm": "Farm 1"}}` | set a variable (`${farm}`) |
| `repeat` | `{"repeat": 3, "steps": [...]}` | repeat (`${i}` = 0, 1, 2) |
| `if` | `{"if": "Allow", "then": [{"tap": "Allow"}]}` | run steps only if something is on screen (permission dialogs, onboarding) |
| `include` | `{"include": "login.json"}` | insert another flow's steps (reuse login everywhere) |
| `log` | `{"log": "logged in as ${email}"}` | a line in the report |

### `explore`

Taps every button on the current screen, one by one: checks each screen it opens for overflow / errors / broken images, takes a screenshot, then goes back. Buttons whose text contains `logout`, `delete`, `حذف`, `تسجيل الخروج`, … are never tapped (`explore_deny` to change the list, `deny` per step).

### `check` with sizes

```json
{ "check": "screen", "sizes": [[320, 568], [360, 640], [390, 844], [430, 932]], "text_scales": [1.0, 1.3, 1.5] }
```

The same screen is re-laid-out at each size and font scale, without restarting the app. Each variant gets its own screenshot in the report, and every problem says the size it appeared at. Set it once for the whole flow with `"check_matrix": {...}`.

---

## Flow settings

| Field | Default | Meaning |
|---|---|---|
| `settle_ms` | 600 | time to let animations finish after each action |
| `timeout_ms` | 20000 | default wait for `expect`, `tap`… |
| `checks` | none disabled | disable individual render checks, for example `{"small_tap_target": false}` |
| `check_every_step` | true | run the screen checks after every step |
| `video` | true | record the run video |
| `show_taps` | true | a blue ring on the phone screen itself where each tap lands, so you can follow the run live |
| `slow_step_ms` | 8000 | slower steps get a `slow_step` warning |
| `fail_on` | overflow, exception, image_error | problem kinds that fail a step |
| `check_matrix` | none | default sizes / text scales / themes / locales for every `check` |
| `accessibility` | false | run WCAG text contrast (`text_contrast`) and unlabeled button (`unlabeled_button`) checks on every `check` |
| `window` | host's | logical window size for headless/desktop runs: `[390, 844]` or `{"width": 390, "height": 844, "dpr": 3}`. Applied before the app starts |
| `loader_types` | none | widget type names of your own loaders (`["SkeletonList"]`, a shimmer, a custom spinner). Material and Cupertino spinners are always known |
| `tappable_types` | none | widget type names `explore` treats as buttons, for your own tappable widgets (built in: `InkWell`, `GestureDetector`, Material/Cupertino buttons, `ListTile`, FAB) |
| `page_types` | none | widget type names that mark a page for `explore`, besides `Scaffold` and `CupertinoPageScaffold` |
| `explore_deny` | logout, delete, حذف… | words `explore` never taps |

---

## Running

```
dart run flowcheck run flowcheck/login.json -d emulator-5554
dart run flowcheck run flowcheck/              # every .json in the folder (files starting with _ are skipped: use them for includes)
dart run flowcheck run flowcheck/ -d linux     # desktop build, fastest loop
dart run flowcheck run flowcheck/ --pick       # pick a phone, emulator, or desktop target with arrow keys
dart run flowcheck devices                     # list connected devices and available emulators (--json)
dart run flowcheck validate flowcheck/*.json   # check files without running
dart run flowcheck schema                      # print the JSON schema
```

Options: `--clear-data` (deletes Android app data before each flow), `-d <device>`, `--pick` (interactive arrow-key device/emulator picker; also opens automatically when `-d` is omitted in a terminal with multiple targets, and launches unlaunched emulators automatically), `--chain`, `--entry <file>` (the file whose `main()` starts the app, default `lib/main.dart`, e.g. `lib/main_dev.dart`), `--flavor <name>`, `--out <dir>`, `--dart-define K=V`, `--no-video`, `--keep-frames`, `--open`.

Each flow normally starts in a separate test process. Persistent app data remains on the device. Use `--clear-data` to explicitly erase Android app data before each flow. For flavored builds supply `--app-id <actual.android.id>`. This deletes local logins and drafts. `--chain` runs flows in one app session and cannot be combined with `--clear-data`.

Exit code is 0 when all flows complete without failed steps. Missing reports and Flutter process failures also produce a nonzero exit code.

Environment placeholders are forwarded to the test device through Flutter compile-time defines. Treat build artifacts and reports as sensitive. Screenshots, app logs, network URLs and values displayed by the app may contain personal data. Use dedicated test accounts.

The runner interacts with Flutter widgets. Native system dialogs and platform views require platform-specific automation or supported simulated plugins. Network monitoring covers Dart `HttpClient` traffic. Native networking and browser requests may be invisible to it.

While it works, flowcheck says what it is doing: dim phase lines while the app builds and installs, then a section per flow with one aligned row per step (✓ passed, ▲ warnings, ✗ failed), an aligned summary table at the end, and a heartbeat with the elapsed time during long silent stretches (a first build can take many minutes). Colors fall back to plain ASCII on consoles that cannot show them. The full raw output always lands in `flutter_output.log` under `--out` (default `flowcheck_report/`).

---

## Run it in CI

Headless (`-d vm`) needs no emulator, and a failed step makes the command exit nonzero, so a workflow is short:

```yaml
name: flowcheck
on: [push, pull_request]
jobs:
  flows:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true
      - run: flutter pub get
      - run: dart run flowcheck run flowcheck/ -d vm
        env:
          APP_PASSWORD: ${{ secrets.APP_PASSWORD }}
      - uses: actions/upload-artifact@v4
        if: always()
        with:
          name: flowcheck-report
          path: flowcheck_report/
```

`APP_PASSWORD` is the secret the flow reads as `${env.APP_PASSWORD}`, so no password is in the repo. The artifact keeps every screenshot and the run video even when the job is red, and `flowcheck_report/junit.xml` lets a reporter action (for example `mikepenz/action-junit-report`) or GitLab / Codemagic list each step by name.

If a plugin in your app needs a real device (camera, Bluetooth, push), `-d vm` cannot run it. Run the same command on an emulator with `reactivecircus/android-emulator-runner`, or on Codemagic, instead of dropping the check.

---

## The report

`flowcheck_report/`

```
index.html                one card per flow
junit.xml                 for CI (GitHub Actions, GitLab, Codemagic)
<flow>/report.html        every step, its screenshot, its problems; filter failed / warnings; tap to zoom
<flow>/report.json        the same as data
<flow>/run.mp4            the whole run as a video, with a blue ring where each tap landed (needs ffmpeg)
                            (capped at 900 frames, about 2m42s per flow; a longer flow prints a note)
<flow>/shots/             step screenshots and the size / font variants
```

---

## How it works

```
flow.json ──► flowcheck CLI ──► integration_test/flowcheck_generated_test.dart
                                   │
                                   ▼  flutter test (desktop) / flutter drive (phone)
                           your real app, started from main()
                                   │
              for each step:  find widget ─► act ─► settle ─► check render tree ─► screenshot
                                   │
                                   ▼
                       report files ──► (phone: sent back over the test driver)
                                   │
                                   ▼
                     index.html · report.html · run.mp4 · junit.xml
```

Code layout: one file per job.

```
lib/src/model/      flow.dart, step_spec.dart, target.dart     what a flow file means
lib/src/engine/     flow_runner.dart, locator.dart, vars.dart  running steps, finding widgets, ${vars}
lib/src/actions/    one file per group of actions + registry.dart
lib/src/checks/     one file per check + screen_scanner.dart + error_collector.dart
lib/src/explore/    explorer.dart                              the auto-tapper
lib/src/capture/    frame_recorder.dart                        screenshots, video frames, tap ring
lib/src/report/     html, json, junit writers
lib/src/cli/        commands (run, devices, init, validate, schema), generator, video
```

Adding an action: a class extending `FlowAction` in `actions/`, listed in `ActionRegistry` and `FlowParser.actions`.
Adding a check: a class extending `ScreenCheck` in `checks/`, listed in `ScreenScanner.all`.

---

## Waiting for the API, and seeing what it did

flowcheck watches every HTTP request the app sends (Dio, package:http, images, plain `dart:io`: they all go through `HttpClient`). After each action it waits until no request is open and no loader is on screen, then moves on, so you never write `wait` for data.

Each step in the report lists its requests (method, path, status, time) and how long it waited. Two warnings come from this:

| kind | when |
|---|---|
| `api_error` | a request answered 4xx/5xx |
| `duplicate_request` | the same GET was sent 3+ times in one step (usually a widget re-fetching on rebuild) |
| `slow_data` | data still loading after `data_timeout_ms` (15 s) |

Turn the automatic wait off with `"wait_for_data": false`, or wait explicitly with `{"wait_until": "network"}`.


## A fake phone: camera, gallery, permissions, location

No system dialog ever opens during a run. The flow says what the phone answers:

```json
{
  "name": "camera_and_location",
  "device": {
    "permissions": {"camera": "grant", "location": "grant"},
    "image": "fixtures/selfie.jpg",
    "location": {"lat": 31.5017, "lng": 34.4668}
  },
  "steps": [
    {"tap": "Take photo"},
    {"expect": "Photo saved"},
    {"set_device": {"permissions": {"camera": "deny"}}, "note": "now the user says no"},
    {"tap": "Take photo"},
    {"expect": "Camera is off. Allow it in settings."},
    {"set_device": {"image": "cancel"}, "note": "the user closes the camera"},
    {"tap": "Take photo"},
    {"expect": "No photo taken"}
  ]
}
```

| key | what it does |
|---|---|
| `permissions` | `"grant"`, `"deny"`, `"deny_forever"` for all, or per permission (`camera`, `microphone`, `location`, `photos`, `notification`, `storage`, …) — answers permission_handler and geolocator |
| `image` | the file the camera and the gallery return (image_picker), or `"cancel"` for a user who backs out. The file is packed into the flow, so a phone run has it too |
| `audio` | optional audio file returned by the fake microphone (`record` plugin channel `com.llfbandit.record/messages`); omit to auto-generate a valid silent WAV file |
| `location` | the position geolocator returns |
| `channels` | any other plugin: `{"channel.name": {"method": value}}`. Active before your `main()` runs, so plugins used at startup (secure storage, path_provider) can be faked too |

`{"set_device": {...}}` changes any of it from that step on. Each step in the report lists what the app asked the phone for (`permission asked: camera → denied`, `image from camera`, `location read: …`).

The `example/` app is a profile page with a camera button and a location button; `example/flowcheck/camera_and_location.json` runs all three cases on it.

Tested: Linux desktop end to end (`camera_and_location`, `themes_and_rtl`, and `network_and_a11y` all pass with 0 warnings), headless runs on Windows too (`-d vm`), plus the unit/widget test suite; the example app ships Android config, but physical Android/iOS devices and Windows raw terminal mode have not yet been verified on real hardware.


## Dark mode and right-to-left

Look at the same screen in dark mode and in another language in one step:

```json
{"check": "screen", "themes": ["dark"], "locales": ["ar", "en"]}
```

`themes` sets the phone's brightness; the app must use `themeMode: ThemeMode.system`
(when the screen does not change in dark mode, the step says so). `locales` sets the
phone's language; an RTL language such as Arabic mirrors the whole layout, so mirrored
overflows and arrows that point the wrong way show up. Each variant has its own
screenshot in the report.

## Compare with approved screenshots

```json
{"name": "profile", "baseline": true, "steps": [ ... ]}
```

The first run saves every step's screenshot in `flowcheck/baseline/<flow>/`. Every
later run compares pixel by pixel: when more than `visual_threshold` percent (0.5 by
default) of the screen changed, the step gets a `visual_change` warning with the
percent and a picture of the changed pixels in red. Small differences in font
smoothing are ignored. Accept the new look with:

```
dart run flowcheck run flowcheck/profile.json -d linux --update-baseline
```

Commit the baseline folder so the whole team compares against the same pictures. Baselines are platform-specific (font rendering differs between Linux, Windows and macOS), so generate and compare them on the same platform your CI uses.
Desktop runs only (a phone has no project folder).

## Offline and slow network

Test "no internet" screens, retry flows, and slow API states without changing the server:

```json
{"network": "offline"}
{"tap": "Sync profile"}
{"expect": "No internet connection"}
{"network": "slow", "delay_ms": 3000, "only": "/orders"}
{"network": "normal"}
```

Offline requests fail with a `SocketException` and show up as `offline` in the step's HTML network table.

## Accessibility checks

Run Flutter's WCAG contrast and screen-reader label guidelines on any screen:

```json
{"check": "screen", "accessibility": true}
```

Or enable it for every `check` step with `"accessibility": true` at the top of the flow. Reports `text_contrast` (below 4.5:1 / 3:1 large text) and `unlabeled_button` (tappable icons/controls missing a semantic label or tooltip).

## Real devices and custom network transports

Set `"device_mode": "real"` in a flow to leave platform plugins installed. The default is `"simulated"`. Real mode cannot be combined with `device` or `set_device`. Native permission dialogs and system UI still require an external platform automation tool or an operator. Use a dedicated test device and account. Flutter widget finders cannot control native dialogs.

Dart `HttpClient` traffic is observed automatically on supported native platforms. For a custom transport, wrap the request in `NetworkWatch.trackExternal` from `package:flowcheck/flowcheck.dart` in your test build.

```dart
final response = await NetworkWatch.trackExternal(
  method: 'GET',
  url: uri,
  send: () => nativeClient.get(uri),
  status: (response) => response.statusCode,
);
```

The wrapper participates in network waiting and simulated offline or slow conditions. Avoid wrapping requests already observed through `HttpClient`, since that records them twice. Common credential query parameters are redacted in reports. Other URL fields, screenshots and application logs may still contain sensitive data. Browser builds are not supported by the current `dart:io` runner.

## Notes

- **Works with any state management.** flowcheck starts your app through its own `main()` and drives it through the widget tree and the `Navigator`. It does not import or know GetX, Bloc, Riverpod, Provider or anything else.
- **Material and Cupertino apps both work.** Spinners (`CircularProgressIndicator`, `CupertinoActivityIndicator`) are recognised as loaders; add your own with `loader_types`. Text fields are found by label or hint (`TextField`) or placeholder (`CupertinoTextField`).
- **Snackbars and toasts: match them by text** (`{"expect": {"text_contains": "Saved"}}`). Libraries such as GetX, fluttertoast or other overlay packages do not show a `SnackBar` widget, so `{"type": "SnackBar"}` only works for the Material `ScaffoldMessenger`.
- **Install it under `dev_dependencies` only**, with `integration_test`. flowcheck needs `flutter_test`, which is why it is not for app dependencies.
- **Mobile first.** Android emulator/phone and iPhone simulator run through `flutter drive`. Web is not supported (the package uses `dart:io`).
- Your app's `main()` must start the app (it usually does). Services that need a real phone (push, camera) behave as they do in any integration test.
- On a phone the report travels back through the test driver; on desktop it is written directly.
- Real backend: flowcheck taps for real. Point it at a test server and a test account.

## Tests of flowcheck itself

```
flutter test
```

runs the package's own test suite (102 tests covering the flow parser, variables, targets, step results, baseline comparison, network conditions, accessibility checks, device/microphone mocks, CLI device picker, schema completeness, and HTML/JUnit/terminal writers).
