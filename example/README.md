# flowcheck example

A small profile-page app with the things that usually make UI tests hard: a camera
button, a permission dialog, the device location, and light/dark/Arabic layouts.
Three ready flow files drive it:

| Flow | What it shows |
|---|---|
| `flowcheck/camera_and_location.json` | fake permissions, fake camera photo, fake location, "user denies" and "user cancels" cases |
| `flowcheck/themes_and_rtl.json` | the same screen in light, dark, Arabic (RTL) and English, with baseline screenshot comparison |
| `flowcheck/network_and_a11y.json` | offline network simulation and WCAG accessibility checks (contrast and button labels) |

## Run a flow

flowcheck is built for phones: the main path is an Android emulator or an iPhone simulator.
From this `example/` folder:

```bash
flutter pub get
dart run flowcheck validate flowcheck/*.json     # check the files, no run
flutter devices                                  # find the emulator / simulator id

dart run flowcheck run flowcheck/camera_and_location.json -d emulator-5554   # Android emulator
dart run flowcheck run flowcheck/camera_and_location.json -d <iphone-sim-id> # iPhone simulator
```

Phone runs use `flutter drive`, so add `flutter_driver` (`sdk: flutter`) to `dev_dependencies`. This
example ships the Android folder (the debug APK builds clean); for an iPhone simulator run, create
the iOS folder on a Mac first with `flutter create --platforms=ios .`.

Desktop (`-d linux`, `macos`, `windows`) is also possible and is the only path run end to end so far;
baseline screenshot comparison works there only.

## What you get

Open `flowcheck_report/index.html`. Each flow has a page with one row per step: a screenshot,
the network calls made in that step, and every check that failed or warned (overflow, broken
images, clipped text, small tap targets). `junit.xml` and `report.json` are in the same folder
for CI.

## Use flowcheck in your own app

```yaml
dev_dependencies:
  integration_test:
    sdk: flutter
  flowcheck: ^0.4.0
```

Then run `dart run flowcheck init` in your app and edit `flowcheck/login.json`. The
[main README](../README.md) lists every action, target type and option.
