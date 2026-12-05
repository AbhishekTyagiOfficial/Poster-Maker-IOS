# Squad Poster (iPhone / Flutter) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the offline cross-platform Flutter project (`squad_poster_flutter`) from `c:\Users\ASUS\Downloads\SquadPoster (2).apk` targeting iPhones via a cloud macOS GitHub Actions workflow that outputs `SquadPoster-unsigned.ipa` ready to sideload from Windows.

**Architecture:** The app wraps the adapted self-contained `assets/web/index.html` inside Flutter's `webview_flutter` (`WKWebView` on iOS, `AndroidWebView` on Android) inside a theme-matched `SafeArea`. Two async `JavaScriptChannel` bridges (`FlutterSaver` and `FlutterStorage`) handle native Photos album saving (`gal` + `share_plus` permission-denied fallback) and atomic JSON persistence (`path_provider`), while `scripts/bootstrap.sh` + GitHub Actions (`macos-latest`) scaffold `ios/` and `android/`, merge privacy keys into `Info.plist`, generate opaque 1024x1024 iOS icons, run `flutter analyze` and `flutter test`, and package `Payload/Runner.app` into `SquadPoster-unsigned.ipa`.

**Tech Stack:** Flutter 3.x (stable), `webview_flutter: ^4.14.1`, `webview_flutter_android: ^4.0.0`, `gal: ^3.0.0`, `share_plus: ^13.0.0`, `path_provider: ^2.1.5`, `image_picker: ^1.1.2`, `cross_file: ^0.3.4`, `flutter_launcher_icons: ^0.14.3`, Node.js v18 (`node` tests for JS bridge/HTML), PowerShell/.NET (`System.Drawing` icon generation, XML validation), GitHub Actions (`macos-latest`).

**Spec:** `docs/superpowers/specs/2026-12-05-squad-poster-ios-design.md`

## Global Constraints

- Do NOT install Flutter SDK on the Windows host; keep `c:\Users\ASUS\Downloads\squad_poster_flutter` clean with CI-bootstrapped `ios/` and `android/` folders.
- Target location: `c:\Users\ASUS\Downloads\squad_poster_flutter`.
- App display name: `Squad Poster`; iOS Bundle ID: `com.elitestrikers.squadposter`; Android `applicationId`: `com.elitestrikers.squadposter.flutter`.
- Preserve 100% UI and artwork parity with `SquadPoster (2).apk` (`Stadium`, `Royal Gold`, `Team Sheet`, `Neon Hex`, `Captain Hero` templates; 5 themes; Hinglish labels; exact 2 export buttons: `Poster download karo` and `JPG (chhoti file)`).
- App must run 100% offline with all fonts and sample assets bundled inside `assets/web/index.html`.
- iOS `Info.plist` must declare `CFBundleDisplayName` (`Squad Poster`), `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, and `NSCameraUsageDescription`, with iOS minimum deployment target `13.0`.
- iOS launcher icon master (`assets/icon/app_icon.png`) must be a 1024x1024 opaque PNG (no alpha channel) + `remove_alpha_ios: true`.
- Export saves PNG/JPG bytes to the `Squad Poster` album (`gal`), falling back automatically to the native Share sheet (`SharePlus.instance.share`) if Photos permission is denied.

## Review Focus

- Invalid/empty/malformed base64 or JSON payloads sent over `FlutterSaver` never throw unhandled exceptions or leave JS export Promises hanging in `"Poster ban raha hai..."`.
- Denied Photos permission invokes the native Share sheet fallback (`'shared'`) or reports `'permission'` cleanly when dismissed/unavailable.
- Multi-MB state JSON (11 base64 player photos + logo + full cutout) writes atomically (`squadposter_state.json.tmp` -> rename) without `.tmp` leftovers, and corrupt/empty JSON recovers gracefully (`null`).
- `assets/web/index.html` retains `viewport-fit=cover`, all 5 templates/fonts/assets, handles first-launch `null` storage cleanly, and falls back to IndexedDB if `window.FlutterStorage` is absent.
- `assets/icon/app_icon.png` is verified 1024x1024 with opaque 24-bit RGB pixel format (zero alpha channel).

---

### Task 1: Repository Setup, Spec Commit, Asset Extraction & Opaque App Icon

**Files:**
- Create: `.gitignore`
- Create: `pubspec.yaml`
- Create: `assets/web/index.html` (extracted raw from `SquadPoster (2).apk`)
- Create: `assets/icon/app_icon.png` (1024x1024 opaque 24-bit RGB PNG from `res/mipmap-xxxhdpi-v4/ic_launcher.png`)
- Test: `test_web/verify_assets.mjs`

**Interfaces:**
- Produces:
  - `pubspec.yaml` defining package name `squad_poster_flutter`, assets (`assets/web/index.html`), dependencies, and `flutter_launcher_icons` config.
  - `assets/web/index.html` (raw copy of `SquadPoster (2).apk` `assets/index.html`, adapted in Task 2).
  - `assets/icon/app_icon.png` (`1024x1024`, 24-bit RGB PNG, no alpha channel).

- [ ] **Step 1: Write asset verification script (`test_web/verify_assets.mjs`) that fails before extraction**

Assert `assets/web/index.html` exists (>400 KB, contains `Squad Poster Maker` and `@font-face`), and `assets/icon/app_icon.png` is a valid PNG with IHDR dimensions `1024x1024` and color type `2` (truecolor RGB, no alpha).

- [ ] **Step 2: Run asset verification script to confirm RED**

Run: `node test_web/verify_assets.mjs`
Expected: FAIL (`ENOENT` because `assets/web/index.html` and `assets/icon/app_icon.png` do not exist yet).

- [ ] **Step 3: Create `.gitignore`, `pubspec.yaml`, extract `assets/web/index.html` from `SquadPoster (2).apk`, and generate 1024x1024 24-bit RGB `assets/icon/app_icon.png` filled with `#030817`**

Use PowerShell `ZipFile` + `System.Drawing.Bitmap(1024, 1024, Format24bppRgb)` with high-quality bicubic scaling over `#030817`.

- [ ] **Step 4: Run asset verification script to confirm GREEN**

Run: `node test_web/verify_assets.mjs`
Expected: PASS (`index.html` valid, `app_icon.png` 1024x1024 colorType=2 RGB).

- [ ] **Step 5: Commit Task 1**

```bash
git add .gitignore pubspec.yaml assets/ docs/ test_web/verify_assets.mjs
git commit -m "chore: initialize project, extract APK assets, and build opaque iOS icon"
```

---

### Task 2: Adapt `assets/web/index.html` with iOS Viewport, `FlutterSaver`, and `FlutterStorage` Bridges

**Files:**
- Modify: `assets/web/index.html:2-5`, `assets/web/index.html:121-130`, `assets/web/index.html:392-406`
- Create: `test_web/bridge_test.mjs`

**Interfaces:**
- Consumes: `assets/web/index.html` from Task 1.
- Produces (JS <-> Dart protocol):
  - `window.FlutterSaver.postMessage(JSON.stringify({ id: string, base64: string, filename: string, mimeType: string }))` -> resolved via `window.__flutterBridgeResolve(id: string, result: string)` (`'ok' | 'shared' | 'permission' | 'error'`).
  - `window.FlutterStorage.postMessage(JSON.stringify({ id: string, action: 'load' | 'save', payload?: string }))` -> resolved via `window.__flutterBridgeResolve(id: string, result: string | null)`.
  - `<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">`.

- [ ] **Step 1: Write failing Node tests in `test_web/bridge_test.mjs`**

Test using Node `vm` + minimal DOM/IndexedDB stubs extracting the `<script>` from `assets/web/index.html` (plus HTML checks):
1. HTML contains `viewport-fit=cover` in `<meta name="viewport">`.
2. HTML contains all 5 template IDs (`stadium`, `gold`, `sheet`, `neon`, `hero`), 5 `@font-face` declarations, and exact export button labels (`Poster download karo`, `JPG (chhoti file)`).
3. `load()` calls `FlutterStorage.postMessage` with `action: 'load'` and resolves state object when `__flutterBridgeResolve` returns valid JSON; returns `null` (falling back to defaults without throwing) when bridge returns `null` or invalid JSON.
4. `persist()` triggers `FlutterStorage.postMessage` with `action: 'save'` and serialized state JSON.
5. `download('png')` calls `FlutterSaver.postMessage` with `{ id, base64, filename, mimeType: 'image/png' }` and updates `#status` for `'ok'`, `'shared'`, `'permission'`, and `'error'` when `__flutterBridgeResolve` resolves.
6. When `window.FlutterStorage` is absent (browser fallback), `load()` and `persist()` fall back to `indexedDB` without throwing.

- [ ] **Step 2: Run `node test_web/bridge_test.mjs` to confirm RED**

Run: `node test_web/bridge_test.mjs`
Expected: FAIL (`viewport-fit=cover` missing, `FlutterStorage`/`FlutterSaver` not implemented).

- [ ] **Step 3: Patch `assets/web/index.html`**

Add `viewport-fit=cover` to `<meta name="viewport">`, implement shared `__flutterCall(channel, payload)` Promise resolver registry (`window.__flutterBridgeResolve`), update `load()` / `persist()` to use `window.FlutterStorage` with IndexedDB fallback, and update `download(ext)` to use `window.FlutterSaver` with Hinglish status feedback for `'ok'`, `'shared'`, `'permission'`, and `'error'`, keeping `window.AndroidSaver` fallback.

- [ ] **Step 4: Run `node test_web/bridge_test.mjs` to confirm GREEN**

Run: `node test_web/bridge_test.mjs`
Expected: PASS (all assertions pass).

- [ ] **Step 5: Commit Task 2**

```bash
git add assets/web/index.html test_web/bridge_test.mjs
git commit -m "feat: add FlutterSaver, FlutterStorage, and viewport-fit-cover bridges to web app"
```

---

### Task 3: Dart Bridge Protocol Parser & Callback Builder (`lib/bridge/bridge_messages.dart`)

**Files:**
- Create: `lib/bridge/bridge_messages.dart`
- Create: `test/bridge_messages_test.dart`

**Interfaces:**
- Consumes: JS bridge JSON schema defined in Task 2.
- Produces:
  - `class FlutterSaverRequest { final String id; final String base64; final String filename; final String mimeType; static FlutterSaverRequest? tryParse(String raw); }`
  - `enum StorageAction { load, save }`
  - `class FlutterStorageRequest { final String id; final StorageAction action; final String? payload; static FlutterStorageRequest? tryParse(String raw); }`
  - `String buildJsBridgeResolveScript(String id, String? result)`

- [ ] **Step 1: Write unit tests in `test/bridge_messages_test.dart`**

Tests covering:
1. Valid `FlutterSaverRequest.tryParse` parses `id`, `base64`, `filename`, `mimeType`.
2. Malformed JSON, non-map JSON, missing `id`, empty `base64`, or missing `filename` returns `null` (never throws).
3. `FlutterStorageRequest.tryParse` parses `'load'` and `'save'` with optional `payload`, and returns `null` for unknown action or missing `id`.
4. `buildJsBridgeResolveScript` safely JSON-encodes both `id` and `result` (including quotes, newlines, and `null`) into `window.__flutterBridgeResolve(..., ...)`.

- [ ] **Step 2: Verify test file structure (Windows has no `flutter`; check syntax/imports carefully; CI executes `flutter test`)**

- [ ] **Step 3: Implement `lib/bridge/bridge_messages.dart`**

Pure `dart:convert` parsing and safe `jsonEncode` JS script construction.

- [ ] **Step 4: Commit Task 3**

```bash
git add lib/bridge/bridge_messages.dart test/bridge_messages_test.dart
git commit -m "feat: add JS bridge message parsers and callback script builder"
```

---

### Task 4: Native `StateStorage` and `PosterSaver` Services

**Files:**
- Create: `lib/services/state_storage.dart`
- Create: `lib/services/poster_saver.dart`
- Create: `test/state_storage_test.dart`
- Create: `test/poster_saver_test.dart`

**Interfaces:**
- Consumes: `FlutterSaverRequest` semantics from Task 3.
- Produces:
  - `class StateStorage { StateStorage({Future<Directory> Function()? directoryProvider}); Future<String?> loadStateJson(); Future<bool> saveStateJson(String payload); }`
  - `abstract class GalleryWriter { Future<bool> hasPermission(); Future<bool> requestPermission(); Future<void> putImageBytes(Uint8List bytes, {required String album, required String name}); }`
  - `abstract class ShareSheetLauncher { Future<bool> shareImageBytes(Uint8List bytes, {required String filename, required String mimeType}); }`
  - `class PosterSaver { PosterSaver({GalleryWriter? galleryWriter, ShareSheetLauncher? shareLauncher}); Future<String> saveBase64Poster({required String base64Data, required String filename, required String mimeType}); }`

- [ ] **Step 1: Write unit tests in `test/state_storage_test.dart` and `test/poster_saver_test.dart`**

`test/state_storage_test.dart`:
1. `loadStateJson()` returns `null` when file does not exist or is empty/whitespace.
2. `saveStateJson()` -> `loadStateJson()` round-trips a multi-MB string accurately and leaves no `.tmp` file behind.
3. `saveStateJson()` overwrites previous data cleanly.

`test/poster_saver_test.dart`:
1. Returns `'error'` for invalid base64 or empty decoded bytes without invoking gallery or share.
2. Checks `hasPermission()`, calls `putImageBytes(..., album: 'Squad Poster', name: filename)` when permitted, and returns `'ok'`.
3. Requests permission when `hasPermission()` is `false`; saves and returns `'ok'` when granted.
4. Falls back to `shareLauncher.shareImageBytes(...)` when permission is denied and returns `'shared'` on success or `'permission'` if sharing fails/unavailable.
5. Returns `'error'` when `putImageBytes` throws.

- [ ] **Step 2: Implement `lib/services/state_storage.dart` and `lib/services/poster_saver.dart`**

`StateStorage` uses `Directory.systemTemp` or `getApplicationDocumentsDirectory()` via constructor DI, writing to `squadposter_state.json.tmp` and renaming atomically to `squadposter_state.json`.
`PosterSaver` implements default `GalGalleryWriter` (`Gal.hasPermission(toAlbum: true)`, `Gal.requestPermission(toAlbum: true)`, `Gal.putImageBytes(bytes, album: 'Squad Poster', name: name)`) and `SharePlusLauncher` (writes temp file via `getTemporaryDirectory()`, shares via `SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: mimeType)], fileNameOverrides: [filename]))`, checks `result.status != ShareResultStatus.unavailable`, cleans up or leaves temp file safely).

- [ ] **Step 3: Commit Task 4**

```bash
git add lib/services/state_storage.dart lib/services/poster_saver.dart test/state_storage_test.dart test/poster_saver_test.dart
git commit -m "feat: implement atomic StateStorage and PosterSaver with Share fallback"
```

---

### Task 5: Flutter `PosterHomePage`, App Entrypoint & Widget Tests

**Files:**
- Create: `lib/poster_page.dart`
- Create: `lib/main.dart`
- Create: `test/poster_page_test.dart`

**Interfaces:**
- Consumes: `lib/bridge/bridge_messages.dart`, `lib/services/poster_saver.dart`, `lib/services/state_storage.dart`.
- Produces:
  - `class SquadPosterApp extends StatelessWidget`
  - `class PosterHomePage extends StatefulWidget { const PosterHomePage({super.key, this.posterSaver, this.stateStorage, this.webViewFactory}); }`
  - Bridge handler methods exposed/testable: `Future<void> handleSaverMessage(String raw, Future<void> Function(String script) evalJs)` and `Future<void> handleStorageMessage(String raw, Future<void> Function(String script) evalJs)` (or extracted `PosterBridgeHandler` class testable cleanly in pure unit + widget tests!).

- [ ] **Step 1: Write `test/poster_page_test.dart`**

Test:
1. `PosterBridgeHandler` processes `FlutterSaver` and `FlutterStorage` messages, invoking `evalJs` with expected `window.__flutterBridgeResolve(...)` scripts (even on invalid JSON / missing IDs—no unhandled exceptions).
2. `SquadPosterApp` / `PosterHomePage` builds inside a `SafeArea` with an injected test placeholder widget builder (`webViewFactory`) and transitions from loading overlay to ready state when `onPageFinished` fires.

- [ ] **Step 2: Implement `lib/poster_page.dart` and `lib/main.dart`**

- Extract `PosterBridgeHandler` in `lib/poster_page.dart` (or `lib/bridge/poster_bridge_handler.dart`) so all JS message handling is 100% unit-testable without native `WKWebView` platform channels.
- Configure `WebViewController` (`JavaScriptMode.unrestricted`, background color matching theme, `addJavaScriptChannel('FlutterSaver', ...)`, `addJavaScriptChannel('FlutterStorage', ...)`, `loadFlutterAsset('assets/web/index.html')`, and `AndroidWebViewController.setOnShowFileSelector` using `ImagePicker().pickImage(source: ImageSource.gallery)` returning `[File(xfile.path).uri.toString()]`).
- Wrap `WebViewWidget` in `SafeArea` inside `Scaffold` using light `#eef2f9` / dark `#060b18` theme matching `index.html`.

- [ ] **Step 3: Commit Task 5**

```bash
git add lib/main.dart lib/poster_page.dart test/poster_page_test.dart
git commit -m "feat: add PosterHomePage WebView container, bridge handler, and widget tests"
```

---

### Task 6: iOS/Android Platform Overrides, `scripts/bootstrap.sh`, CI Workflows & Guide

**Files:**
- Create: `overrides/ios/apply_ios_overrides.mjs` (or Python/PlistBuddy inside `scripts/bootstrap.sh`) + `overrides/ios/info_plist_overrides.json`
- Create: `overrides/android/AndroidManifest.xml`
- Create: `scripts/bootstrap.sh`
- Create: `.github/workflows/build-ios-ipa.yml`
- Create: `codemagic.yaml`
- Create: `README.md`
- Create: `test_web/verify_ci_and_config.mjs`

**Interfaces:**
- Consumes: `pubspec.yaml`, `assets/icon/app_icon.png`, `lib/`, `test/`.
- Produces: Complete macOS CI & Sideloadly unsigned `.ipa` build pipeline.

- [ ] **Step 1: Write config/CI verification script `test_web/verify_ci_and_config.mjs`**

Verify `overrides/ios/info_plist_overrides.json` has `CFBundleDisplayName` = `Squad Poster` and all 3 privacy keys (`NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, `NSCameraUsageDescription`), `overrides/android/AndroidManifest.xml` parses as valid XML, `scripts/bootstrap.sh` references non-destructive `/tmp/scaffold` creation, `13.0` iOS deployment target, `com.elitestrikers.squadposter.flutter` Android applicationId, and `.github/workflows/build-ios-ipa.yml` runs `bootstrap.sh`, `flutter analyze`, `flutter test`, `flutter build ios --release --no-codesign`, and `Payload/Runner.app` -> `SquadPoster-unsigned.ipa`.

- [ ] **Step 2: Run verification script to confirm RED**

Run: `node test_web/verify_ci_and_config.mjs`
Expected: FAIL (files missing).

- [ ] **Step 3: Create overrides, `scripts/bootstrap.sh`, `.github/workflows/build-ios-ipa.yml`, `codemagic.yaml`, and Hinglish + English `README.md`**

- `scripts/bootstrap.sh`:
  - Scaffolds `ios/` and `android/` in `mktemp -d` via `flutter create --org com.elitestrikers --project-name squad_poster_flutter --platforms=ios,android`
  - Copies `ios/` and `android/` into project root if not present
  - Uses `/usr/libexec/PlistBuddy` (or `python3 plistlib`) on macOS to merge `CFBundleDisplayName` (`Squad Poster`), `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, `NSCameraUsageDescription` into `ios/Runner/Info.plist`
  - Updates iOS deployment target to `13.0` in `ios/Podfile` and `ios/Runner.xcodeproj/project.pbxproj`
  - Updates `android/app/build.gradle(.kts)` `applicationId` to `com.elitestrikers.squadposter.flutter` and copies `overrides/android/AndroidManifest.xml`
  - Runs `flutter pub get` and `dart run flutter_launcher_icons`
- `.github/workflows/build-ios-ipa.yml`: runs on `macos-latest`, sets up Flutter stable (`subosito/flutter-action@v2`), runs `bash scripts/bootstrap.sh`, `flutter analyze`, `flutter test`, `flutter build ios --release --no-codesign`, packages `Payload/Runner.app` -> `SquadPoster-unsigned.ipa`, uploads `SquadPoster-unsigned-ipa` artifact.

- [ ] **Step 4: Run ALL local verification scripts (`verify_assets.mjs`, `bridge_test.mjs`, `verify_ci_and_config.mjs`)**

Run: `node test_web/verify_assets.mjs; node test_web/bridge_test.mjs; node test_web/verify_ci_and_config.mjs`
Expected: PASS on all checks.

- [ ] **Step 5: Commit Task 6**

```bash
git add overrides/ scripts/ .github/ codemagic.yaml README.md test_web/verify_ci_and_config.mjs
git commit -m "chore: add iOS/Android overrides, CI bootstrap, unsigned IPA workflow, and guide"
```

---

## Self-Review

- **Spec coverage:** Every requirement in `docs/superpowers/specs/2026-12-05-squad-poster-ios-design.md` maps directly to Tasks 1–6 (opaque 1024x1024 icon, adapted HTML with `viewport-fit=cover` + `FlutterSaver` + `FlutterStorage`, Dart `PosterSaver` with `gal` + `share_plus` fallback, atomic `StateStorage`, `PosterHomePage` + Android picker, `Info.plist` privacy keys + iOS 13.0 + separate Android ID, GitHub Actions `SquadPoster-unsigned.ipa`, Codemagic, Hinglish guide).
- **Type consistency:** `FlutterSaverRequest`, `FlutterStorageRequest`, `buildJsBridgeResolveScript`, `StateStorage.loadStateJson` / `saveStateJson`, `PosterSaver.saveBase64Poster`, `GalleryWriter`, `ShareSheetLauncher`, and `PosterBridgeHandler` match across Tasks 3, 4, and 5.
- **Review Focus coverage:** All 5 edge cases have explicit tests in Tasks 1, 2, 3, 4, and 5.
