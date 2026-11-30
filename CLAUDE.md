# Force Fastener Rate Book

Flutter app (Android) for Force Fastener screws: list prices per box, customers with a
discount or margin and special rates, price lists as PDF / picture / WhatsApp message.
English and Gujarati. Data stays on the phone (no server); backups are JSON files in the
same format as the old web app's (com.forcefastener.rates), so its backups restore here.

## Commands

```sh
flutter pub get && flutter gen-l10n
flutter analyze
flutter test
dart format $(git ls-files '*.dart')
python3 tool/gen_l10n.py     # after editing tool/strings.tsv
python3 tool/make_seed.py    # after editing tool/seed/prices.json
python3 tool/make_icons.py   # after changing assets/images/mark.png
flutter test tool/screenshots/screenshots_test.dart --update-goldens   # PNGs + sample PDF in tool/screenshots/shots/
```

Cloud sessions have no Flutter SDK or pub.dev. Push and let `.github/workflows/build.yml` check it:
it formats the Dart code and commits that back (pull before the next push), runs analyze and tests,
pushes screenshots to the `ci-shots` branch, builds the APK and publishes the `test-build` pre-release.
Read CI logs with `curl https://api.github.com/repos/<owner>/force-fastener-app/actions/runs` and
`.../actions/jobs/<id>/logs` (artifact downloads are blocked; use the ci-shots branch for pictures).

## Rules

- Every user-facing text goes in `tool/strings.tsv` with English and Gujarati; never edit `lib/l10n/*.arb` by hand.
- Money is an `int` of paise, per box. Show it with `fmtNum` / `fmtRs` (Indian grouping). JSON keeps rupees, like the old app.
- Screens read `context.store` and change data only through `AppStore` methods.
- Every screen must fit a 360 dp phone at text scale 1.3 in both languages; `test/screens_test.dart` sweeps them.
- New prices that ship with the app: change `tool/seed/prices.json` and give `update` a new id, so phones take them once.
- Phone features (share, save to Downloads, pick a file, open WhatsApp) go through `lib/platform/device.dart`
  to `MainActivity.kt`; there are no plugins.
- `android/app/test-signing.jks` (password ff-test) is committed on purpose so test builds update each other.
  It is not a Play Store key.
