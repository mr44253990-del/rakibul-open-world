# APK Build — Rakibul Open World (Godot 4.3, Android)

Date: 2026-11-27
Status: **SUCCESS ✅** — debug APK built by GitHub Actions and downloaded locally.

## Download

- **GitHub Actions run:** https://github.com/mr44253990-del/rakibul-open-world/actions/runs/46029665632
- **Artifact (needs GitHub login to download):** `rakibul-open-world-android`
  (on the run page → Artifacts → `rakibul-open-world-android`)
- **APK file:** `rakibul-open-world-debug.apk`
- **Local copy:** `~/workspace/exports/apk-build/rakibul-open-world-android/rakibul-open-world-debug.apk`
  (not committed to git — `exports/` is gitignored)
- **Repo:** https://github.com/mr44253990-del/rakibul-open-world (branch `main`,
  commit `004de21`)

## Size — honest note

- **APK: 173 MB** (artifact zip: 180,420,259 bytes ≈ 172 MB)
- This is **not** a small APK, even though the export targets arm64 only
  with ETC2/ASTC compression. Biggest parts inside the APK:
  - `lib/arm64-v8a/libgodot_android.so` — 62.5 MB (debug build, not stripped)
  - `libc++_shared.so` — 6.6 MB
  - Duplicate Grass normal maps (NormalDX + NormalGL variants) — ~10 MB each
  - Game assets (131 GLBs, PBR textures, imported `.ctex` files)
- To make it smaller later: use a **release** export (stripped `.so`),
  remove the unused NormalDX/NormalGL duplicate textures, and drop unused
  FBX/OBJ copies in `assets/city-kit-roads/Models/`.

## What the APK is

- Debug APK, signed with a debug keystore generated inside CI
  (never committed; a fresh one is generated on every run).
- Package: `com.rakibul.openworld`, version 5.0 (code 5), arm64-v8a only.
- Install: `adb install rakibul-open-world-debug.apk`
  (Android will warn that it is a debug build.)
- Verified locally: valid ZIP/Android package, contains
  `AndroidManifest.xml`, `lib/arm64-v8a/libgodot_android.so`,
  `META-INF/MANIFEST.MF`, 1175 entries.

## Workflow

- File: `.github/workflows/android-apk.yml`
- Triggers: push to `main` + manual `workflow_dispatch`.
- Runner: `ubuntu-latest` + container `barichello/godot-ci:4.3`.
- Steps: Checkout → Prepare Android export environment → Import →
  Build debug APK → Upload artifact (`actions/upload-artifact@v4`).
- Successful run: **46029665632**, 2m14s, all steps green.

## Errors fixed (3 attempts)

1. **Run 46027094455 — failed in 0s, "workflow file issue", zero jobs.**
   Cause: a step with `if: ${{ secrets.ANDROID_KEYSTORE_BASE64 != '' }}`
   made GitHub reject the whole workflow file at parse time.
   Fix: removed that step (debug APK needs no release keystore).
   Also removed the `export-release || export-debug` fallback.
2. **Run 46028320705 — failed at "Build debug APK".**
   Cause: the `barichello/godot-ci:4.3` image ships no export templates
   at `$HOME/.local/share/godot/export_templates/4.3.stable`, no debug
   keystore, and no Java/Android SDK paths in editor settings.
   Fix: new "Prepare Android export environment" step — copies templates
   from the image (fallback: download the 4.3 export-templates `.tpz`),
   detects the Android SDK (`/usr/lib/android-sdk`) and Java 17,
   generates a debug keystore with `keytool`, writes
   `editor_settings-4.3.tres` with the SDK/Java/keystore paths.
3. **Run 46029193982 — failed at "Build debug APK", error list EMPTY.**
   Cause: Godot 4.3's Android export silently fails
   (`has_valid_project_configuration` sets `valid=false` with no message)
   when ETC2/ASTC texture import is off.
   Diagnosis: read the Godot 4.3 source
   (`platform/android/export/export_plugin.cpp`,
   `editor/import/resource_importer_texture_settings.cpp`).
   Fix: added `textures/vram_compression/import_etc2_astc=true` to
   `project.godot` (commit `004de21`). Also installed
   `platforms;android-34` + `build-tools;34.0.0` via sdkmanager
   (the image only had build-tools 33.0.2).

## Release (signed) APK — not done

- No keystore secrets are configured in the repo. A signed release APK
  needs repository secrets `ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
  `ANDROID_KEY_PASSWORD` and a release export step that references them.
- The debug APK above is enough to install and playtest on Android.
