# Android build pipeline

`.github/workflows/android-build.yml` runs on every push to `main` (i.e. every merge) and on manual dispatch.

Steps: checkout → JDK 17 + Android SDK → Godot (version from `GODOT_VERSION`) with export templates →
asset import → `tests/run_tests.gd` (a failing test stops the build) → export → publish.

## Outputs
- **Workflow artifact** `territory-capture-apk-<run>` (kept 90 days).
- **GitHub pre-release** `build-<run>` with the APK(s) attached (permanent, easiest to download on a phone).
- `version/code` is stamped with the run number in CI only; `export_presets.cfg` in the repo is unchanged.

## Signing
- Debug APK: always built, signed with a throw-away debug keystore generated in the job.
- Release APK: built only when these repository secrets exist (Settings → Secrets and variables → Actions):

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 release.keystore` |
| `ANDROID_KEY_ALIAS` | key alias |
| `ANDROID_KEYSTORE_PASSWORD` | keystore / key password (Godot uses one password for both) |

Keep the release keystore backed up outside GitHub; losing it means installed users cannot update.

## Maintenance
When `GODOT_VERSION` changes, check Godot's "Exporting for Android" page and update `ANDROID_PLATFORM`,
`ANDROID_BUILD_TOOLS`, `ANDROID_NDK`, `ANDROID_CMAKE` at the top of the workflow, and the
`editor_settings-<version>.tres` file name in the "Point Godot at the Android SDK" step.
