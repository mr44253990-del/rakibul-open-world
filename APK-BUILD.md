# APK Build — Rakibul Open World (Godot 4.3, Android)

Date: 2026-11-28
Status: **SUCCESS ✅** — debug + release APKs built by GitHub Actions (v11) and downloaded locally.

## v11 — debug + release APKs (2026-11-28, cinematic upgrade: Kenney assets, lighting/sky/rainbow, wet roads, grass bend, HUD polish)

- **GitHub Actions run:** https://github.com/mr44253990-del/rakibul-open-world/actions/runs/46118100807
  (commit `9049de7`, branch `main`; push-triggered; success in ~3m21s, first try — no retries needed)
- **Artifacts (needs GitHub login to download, on the run page → Artifacts):**
  - `rakibul-open-world-android-debug` — `rakibul-open-world-debug.apk`, **299 MB** (298,721,178 bytes, 284.9 MiB)
  - `rakibul-open-world-android-release` — `rakibul-open-world-release.apk`, **297 MB** (297,357,255 bytes, 283.6 MiB)
  - `rakibul-open-world-release-keystore` — `release.keystore` + `release-keystore-info.txt`
- **Local copies:** `~/workspace/exports/apk-build/rakibul-open-world-v11/`
  (not committed to git — `exports/` is gitignored)
- **Verified locally:** both files are valid Android packages
  (`AndroidManifest.xml` present, 1944 entries each, arm64-v8a only,
  `lib/arm64-v8a/libgodot_android.so` present, `classes.dex` present);
  debug detected as "Android package (APK)" by `file`, release as a zip
  archive (normal for a signed APK). Debug signed `META-INF/ANDROIDD`,
  release signed `META-INF/RAKIBUL`. Both signed.
- **Size — honest note:** v11 grew only slightly (v10: 297/296 MB →
  v11: 299/297 MB, about +1.7 MB each). The 65 Kenney models are small
  (~4.9 MB) and the 12 new tour screenshots add ~7 MB to the packed
  project; the 199 Poly Pizza GLBs + PBR textures still dominate.
  The release APK is still barely smaller than debug: assets dominate,
  not build type.
- **Keystore warning (unchanged):** the release keystore is generated
  fresh each CI run and uploaded as an artifact (this run's copy is in
  the local folder above); it is NOT a repo secret, so a future build
  with a different keystore will NOT install over this one as an update.
  To fix: put this run's keystore into repo secrets (see the workflow
  header comment).
- **Landscape:** the v11 APK is built from the project with
  `window/handheld/orientation=0` (Landscape).
- **What is in this build:** v11 cinematic upgrade — 65 Kenney CC0
  models (16 trees, 15 cars, 8 buildings, 26 props), time-of-day
  lighting grades + twilight fix, cloud-dome shader, rainbow,
  valley fog, wet roads + puddles, PBR road resurface, grass
  player-bend, snow shader, HUD polish. Self-test 369 PASS, 12 tour
  screenshots verified (see `screenshots/v11_*.png`, `REMAINING-V11.md`).

## v10 — debug + release APKs (2026-11-28, airport + island + plane + skybox + smart map)

- **GitHub Actions run:** https://github.com/mr44253990-del/rakibul-open-world/actions/runs/46105566286
  (commit `f330fc1`, branch `main`; push-triggered; success in ~3m, first try — no retries needed)
  - This run **supersedes run 46101011204** (commit `237ef89`, also
    success, same sizes): the earlier APKs did NOT include the FullMap
    size fix found by the screenshot tour. The local copies below are
    from run 46105566286, which includes it.
- **Artifacts (needs GitHub login to download, on the run page → Artifacts):**
  - `rakibul-open-world-android-debug` — `rakibul-open-world-debug.apk`, **297 MB** (296,972,491 bytes, 283.2 MiB)
  - `rakibul-open-world-android-release` — `rakibul-open-world-release.apk`, **296 MB** (295,608,568 bytes, 281.9 MiB)
  - `rakibul-open-world-release-keystore` — `release.keystore` + `release-keystore-info.txt`
- **Local copies:** `~/workspace/exports/apk-build/rakibul-open-world-v10/`
  (not committed to git — `exports/` is gitignored)
- **Verified locally:** both files are valid Android packages
  (`AndroidManifest.xml` present, 1789 entries each, arm64-v8a only,
  `lib/arm64-v8a/libgodot_android.so` present, `classes.dex` present);
  debug detected as "Android package (APK)" by `file`, release as a zip
  archive (normal for a signed APK). Debug signed `META-INF/ANDROIDD`,
  release signed `META-INF/RAKIBUL`. Both signed.
- **Download hiccup (fixed):** the first `gh run download` failed with
  "no space left on device" — the VM's `/tmp` is a 512 MB tmpfs and the
  artifact zips are ~290 MB. Re-ran with `TMPDIR` pointed at the
  workspace (`~/workspace/exports/apk-build/.tmp`) and it worked.
- **Size — honest note:** v10 grew again (v9: 290/289 MB → v10:
  297/296 MB). The new island/airport/plane content is mostly procedural
  code (tiny), but the export also packs the committed `reference-images/`
  (now ~7 MB with the 3 new v10 references). The release APK is still
  barely smaller than debug: assets dominate, not build type.
- **Keystore warning (unchanged):** the release keystore is generated
  fresh each CI run and uploaded as an artifact; it is NOT a repo secret,
  so a future build with a different keystore will NOT install over this
  one as an update. To fix: put this run's keystore into repo secrets
  (see the workflow header comment).
- **Landscape:** the v10 APK is built from the project with
  `window/handheld/orientation=0` (Landscape).

## v9 — debug + release APKs (2026-11-28, visual / grass update)

- **GitHub Actions run:** https://github.com/mr44253990-del/rakibul-open-world/actions/runs/46096901201
  (commit `bac75c8`, branch `main`; push-triggered; success in 3m35s, first try — no retries needed)
- **Artifacts (needs GitHub login to download, on the run page → Artifacts):**
  - `rakibul-open-world-android-debug` — `rakibul-open-world-debug.apk`, **290 MB** (290,048,395 bytes, 276.6 MiB)
  - `rakibul-open-world-android-release` — `rakibul-open-world-release.apk`, **289 MB** (288,684,472 bytes, 275.3 MiB)
  - `rakibul-open-world-release-keystore` — `release.keystore` + `release-keystore-info.txt`
- **Local copies:** `~/workspace/exports/apk-build/rakibul-open-world-v9/`
  (not committed to git — `exports/` is gitignored)
- **Verified locally:** both files are valid Android packages
  (`AndroidManifest.xml` present, 1774 entries each, arm64-v8a only,
  `lib/arm64-v8a/libgodot_android.so` present, `classes.dex` present);
  debug detected as "Android package (APK)" by `file`, release as a zip
  archive (normal for a signed APK). Both signed.
- **Size — honest note:** v9 grew again (v8: 266/265 MB → v9: 290/289 MB).
  The grass itself is procedural code (tiny), but the export now also
  packs the committed `reference-images/` (3.6 MB) and the v9 screenshots
  are excluded — the rest of the growth is re-import variance of the 199
  GLBs + PBR textures. The release APK is still barely smaller than
  debug: assets dominate, not build type. Real size cuts need asset work
  (fewer/smaller GLBs, texture downscale), not a different build type.
- **Keystore warning (unchanged from v8):** the release keystore is
  generated fresh each CI run and uploaded as an artifact; it is NOT a
  repo secret, so a future build with a different keystore will NOT
  install over this one as an update. To fix: put this run's keystore
  into repo secrets (see the workflow header comment).
- **Landscape:** the v9 APK is built from the project with
  `window/handheld/orientation=0` (Landscape).

## v8 — debug + release APKs (2026-11-27, overnight mission)

- **GitHub Actions run:** https://github.com/mr44253990-del/rakibul-open-world/actions/runs/46053696067
  (commit `48c6777`, branch `main`; push-triggered; success — a second duplicate
  workflow_dispatch run 46053702850 also started; the push run is the one downloaded)
- **Artifacts (needs GitHub login to download, on the run page → Artifacts):**
  - `rakibul-open-world-android-debug` — `rakibul-open-world-debug.apk`, **266 MB**
  - `rakibul-open-world-android-release` — `rakibul-open-world-release.apk`, **265 MB**
  - `rakibul-open-world-release-keystore` — `release.keystore` (2.6 KB) + `release-keystore-info.txt`
- **Local copies:** `~/workspace/exports/apk-build/rakibul-open-world-v8/`
  (not committed to git — `exports/` is gitignored)
- **Verified locally:** both files are valid Android packages
  (`AndroidManifest.xml` present, 1757 entries each, arm64-v8a only,
  `libgodot_android.so` 65 MB debug / 60 MB release, `classes.dex` present); both signed —
  debug carries `META-INF/ANDROIDD.SF/RSA`, release carries `META-INF/RAKIBUL.SF/RSA`.
- **Size — honest note:** release (265 MB) is barely smaller than debug (266 MB) — assets
  dominate: 199 Poly Pizza GLBs + PBR textures. v8 is bigger than v7 (241 MB) because of
  +51 new models. Real size cuts need asset work, not a different build type.
- **Landscape:** the v8 APK is built from the project with `window/handheld/orientation=0`
  (Landscape) — the game now launches in landscape on Android.

## v7 — debug + release APKs (2026-11-27)

- **GitHub Actions run:** https://github.com/mr44253990-del/rakibul-open-world/actions/runs/46037381169
  (commit `ec97ae1`, branch `main`; 2m55s)
- **Artifacts (needs GitHub login to download, on the run page → Artifacts):**
  - `rakibul-open-world-android-debug` — `rakibul-open-world-debug.apk`, **241 MB**
  - `rakibul-open-world-android-release` — `rakibul-open-world-release.apk`, **240 MB**
  - `rakibul-open-world-release-keystore` — `release.keystore` (2.6 KB) + `release-keystore-info.txt`
    (alias `rakibul`; store/key password in the info file — keep both together,
    never commit them; see below)
- **Local copies:** `~/workspace/exports/apk-build/rakibul-open-world-v7/`
  (not committed to git — `exports/` is gitignored)
- **Verified locally:** both files are valid Android packages
  (`AndroidManifest.xml` present, 1605 entries each, arm64-v8a only,
  `libgodot_android.so` 60 MB); both signed — the release APK carries
  `META-INF/RAKIBUL.SF` + `META-INF/RAKIBUL.RSA`, i.e. it was signed with
  the generated release keystore, not the debug keystore.
- **Size — honest note:** the release APK (240 MB) is barely smaller
  than the debug one (241 MB). The release `.so` is stripped, but the
  assets dominate now: 148 Poly Pizza GLBs + textures + the earlier 131
  GLBs/PBR textures. Real size cuts need asset work (drop unused models,
  compress textures), not a different build type.

### Release signing — how it works now (v7)
- No repo secret with a release keystore exists, so the workflow
  generates a NEW release keystore in CI with
  `keytool -genkeypair -alias rakibul` (fresh random password each run)
  and signs the release APK with it.
- The generated keystore + its credentials are uploaded as the
  `rakibul-open-world-release-keystore` artifact. **Future updates MUST
  reuse this same keystore** (store it as repo secrets
  `ANDROID_KEYSTORE_BASE64` / `ANDROID_KEYSTORE_PASSWORD` /
  `ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD` and teach the workflow to
  decode it) — a new keystore means Android treats the app as a
  different app and users cannot update in place.

### Two build failures fixed on the way (v7)
1. **Run 46035432406** — release export failed with
   "Code Signing: Could not find keystore". Cause: the release keystore
   was only set in `editor_settings-4.3.tres`; Godot 4.3 does not read
   the signing keystore from editor settings for release builds.
2. **Run 46036403449** — debug export failed with "Either Debug
   Keystore, Debug User AND Debug Password settings must be configured
   OR none of them". Cause: keystore lines appended to
   `export_presets.cfg` are IGNORED by Godot 4.3 for secret options
   (they belong in `.godot/export_credentials.cfg`). Proven by local
   reproduction with the same Godot 4.3 binary and confirmed against
   the 4.3 source (`export_plugin.cpp`, `editor_export_preset.cpp`).
   **Fix that works:** the `GODOT_ANDROID_KEYSTORE_*` environment
   variables on both export steps (`DEBUG_PATH/USER/PASSWORD` and
   `RELEASE_PATH/USER/PASSWORD`). Verified locally: with them set, no
   keystore error appears for `--export-debug` or `--export-release`.

## v5 — debug APK only (2026-11-27)

- **GitHub Actions run:** https://github.com/mr44253990-del/rakibul-open-world/actions/runs/46029665632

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
