# Squad Poster (iPhone / Flutter) — Design Document

**Date:** 2026-12-05  
**Size:** Full Project (new cross-platform Flutter app targeting iOS and Android)  
**Target Workspace Location:** `c:\Users\ASUS\Downloads\squad_poster_flutter`  
**Source App:** `c:\Users\ASUS\Downloads\SquadPoster (2).apk` (`com.elitestrikers.squadposter`, "Squad Poster")

---

## 1. Intent and Why

The user created an Android APK (`SquadPoster (2).apk`) for **Squad Poster Maker** and wants the exact same application built with **Flutter** so they can install it onto iPhones from their **Windows laptop**.

Inspecting `SquadPoster (2).apk` showed that the Android app is a thin WebView wrapper around a self-contained offline HTML5 Canvas app:
- `AndroidManifest.xml` defines `com.elitestrikers.squadposter` (`Squad Poster`, `MainActivity`).
- `assets/index.html` (489,607 bytes, 412 lines) contains the entire app offline:
  - 5 poster templates (`Stadium`, `Royal Gold`, `Team Sheet`, `Neon Hex`, `Captain Hero`),
  - 5 color themes (`blue`, `red`, `green`, `gold`, `purple`),
  - 5 embedded WOFF2 fonts (`PA`, `PK`, `PM`, `PO` 400 and 600),
  - Embedded base64 sample player photos and logo (`ASSETS`),
  - Hinglish UI controls for match details, Captain/VC/WK roles, full-body cutout + background removal, Playing 11 photo framing sliders, bench players, and team/logo/headings,
  - IndexedDB state persistence (`squadposter` DB, `s` store, `state` key),
  - High-res `2x` (`2340 x 2560`) PNG/JPG export from a `1170 x 1280` Canvas.
- `classes.dex` (`MainActivity`) loads `assets/index.html` at `https://squadposter.local/`, exposes `window.AndroidSaver.save(base64, filename, mimeType)` to save exported images to `Pictures/Squad Poster`, and hooks `onShowFileChooser` (`image/*`) for picking photos.

---

## 2. Goals, Non-Goals, and Anti-Goals

### Goals
- **Visual & Functional Parity:** Exact same UI, Hinglish copy, 5 poster templates, 5 themes, fonts, background cutout tool, and `2340 x 2560` PNG/JPG poster output as `SquadPoster (2).apk`.
- **100% Offline App:** All fonts, sample photos, and UI bundled locally inside Flutter assets.
- **Native iPhone Photos Saving (+ Share Fallback):** Save exported PNG/JPG posters directly to the iPhone Photos library in a `Squad Poster` album (`gal`), with automatic fallback to the native iOS Share sheet (`share_plus`) if Photos permission is denied.
- **Reliable iPhone Persistence:** Persist team details, player names, and uploaded player/logo photos reliably in native app documents storage (`path_provider`) so iOS `WKWebView` restarts or app reinstalls/updates do not wipe saved squads.
- **Native iPhone Photo Picking:** Support `<input type="file" accept="image/*">` natively inside iOS `WKWebView` with proper `Info.plist` privacy permissions.
- **Windows-Friendly iPhone Installation:** Include an automated GitHub Actions macOS workflow (and `codemagic.yaml`) that generates a ready-to-install `SquadPoster-unsigned.ipa` artifact so the user can download it on their Windows laptop and install it onto iPhones using **Sideloadly** (or AltStore) with a free Apple ID.

### Non-Goals
- Rewriting the 5 HTML5 Canvas 2D rendering engines into Dart `CustomPainter`.
- Adding user login, remote servers, or new poster templates.
- Public Apple App Store submission (personal `Elite Strikers` defaults and sample player photos stay intact for parity with `SquadPoster (2).apk`).
- Upgrading existing Android `SquadPoster (2).apk` installs in-place (Android target is a fresh secondary build).

### Anti-Goals
- **Installing multi-GB SDKs unnecessarily on the user's Windows PC:** Even with Flutter on Windows, Windows cannot compile an `.ipa`. Cloud macOS CI handles native scaffolding, analysis, unit/widget tests, icon generation, and `.ipa` packaging cleanly.
- **Data loss on iOS:** Relying solely on `WKWebView` `file://` IndexedDB across app launches/updates.
- **Broken buttons or iOS permission crashes:** Missing `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, or `NSCameraUsageDescription` keys in `Info.plist`, or alpha channel transparency left in iOS app icons.

---

## 3. Approaches Considered

1. **Flutter WebView + Native iOS Photo Save & Storage Bridges + Cloud Unsigned `.ipa` CI (Chosen):**
   - *Design:* Bundle the adapted offline `assets/web/index.html` in Flutter (`webview_flutter`), bridge export saving to `gal` (+ `share_plus` permission-denied fallback), bridge state persistence to `path_provider` JSON file storage, and build `SquadPoster-unsigned.ipa` on GitHub Actions `macos-latest` for Sideloadly installation from Windows.
   - *Pros:* 100% pixel-identical poster artwork, zero visual drift, keeps Windows PC clean, produces a real installable `.ipa`.
   - *Cons:* Uses free Apple ID sideloading from Windows (requires refreshing in Sideloadly every 7 days unless later built with a paid Apple Developer account).

2. **Pure Native Flutter Rewrite (Dart UI + `CustomPainter`):**
   - *Trade-off:* High complexity and risk of visual discrepancies across brushed silver text, neon glows, hex clipping, and flood-fill cutouts, with identical iOS signing constraints.

3. **Offline PWA via Safari "Add to Home Screen":**
   - *Trade-off:* Avoids `.ipa`/7-day signing, but is not a Flutter/`.ipa` app. Rejected because user chose Approach 1.

---

## 4. Architecture & Decisions

### 4.1 Project Layout & CI-Bootstrapped Native Scaffolding *(Settled)*
- **Decision (Call Made):** Do **not** install the Flutter SDK onto the user's Windows PC. Keep `c:\Users\ASUS\Downloads\squad_poster_flutter` as a clean Flutter source repository with checked-in platform overrides and an automated bootstrap script (`scripts/bootstrap.sh`) run by macOS CI (and usable on any Mac):
  - Checked-in files:
    - `pubspec.yaml`
    - `lib/main.dart`, `lib/poster_page.dart`, `lib/services/poster_saver.dart`, `lib/services/state_storage.dart`
    - `test/` (unit & widget tests covering JS bridge payloads, storage persistence, and save/permission fallback behavior)
    - `assets/web/index.html`
    - `assets/icon/app_icon.png` (1024x1024 opaque square icon generated from `SquadPoster (2).apk`'s `res/mipmap-xxxhdpi-v4/ic_launcher.png`)
    - `overrides/ios/Runner/Info.plist`
    - `scripts/bootstrap.sh`
    - `.github/workflows/build-ios-ipa.yml` and `codemagic.yaml`
    - `README.md` (simple step-by-step Hinglish + English guide for GitHub upload -> downloading `SquadPoster-unsigned.ipa` -> installing on iPhone via Sideloadly on Windows)
  - During CI / Mac setup (`scripts/bootstrap.sh`), Flutter scaffolds `ios/` and `android/` inside a temporary directory (`flutter create --org com.elitestrikers --project-name squad_poster_flutter --platforms=ios,android /tmp/scaffold`) and copies only `ios/` and `android/` into the repo root so `lib/`, `test/`, `pubspec.yaml`, and `assets/` are never overwritten. It then patches `ios/Runner/Info.plist`, ensures iOS minimum deployment target (`13.0`), updates Android `applicationId` to `com.elitestrikers.squadposter.flutter` + Android storage/gallery permissions, and runs `flutter pub get` + `dart run flutter_launcher_icons`.

### 4.2 Packages (`pubspec.yaml`)
- `webview_flutter: ^4.14.1` (brings `webview_flutter_wkwebview` for iOS and `webview_flutter_android` for Android)
- `gal: ^3.0.1` (`Gal.hasPermission`, `Gal.requestPermission`, `Gal.putImageBytes` saving to `'Squad Poster'` album)
- `share_plus: ^13.3.1` (iOS Share sheet fallback if Photos permission is denied)
- `path_provider: ^2.1.5` (reads/writes `squadposter_state.json` in `getApplicationDocumentsDirectory()`)
- Dev dependencies: `flutter_test`, `flutter_lints`, `flutter_launcher_icons` (`ios: true`, `remove_alpha_ios: true`, `android: true`)

### 4.3 HTML / JS Adaptations (`assets/web/index.html`)
Starting from `SquadPoster (2).apk`'s `assets/index.html`:
1. **Viewport:** Update `<meta name="viewport">` to `width=device-width,initial-scale=1,viewport-fit=cover` for iPhone safe-area compatibility alongside Flutter's `SafeArea`.
2. **Async Save Bridge (`FlutterSaver`) & UI Parity *(Call Made)*:**
   - Keep the **exact same 2 export buttons** (`Poster download karo` and `JPG (chhoti file)` — no extra Share button added to UI).
   - Add an async Promise bridge in `download(ext)` via `window.FlutterSaver.postMessage(JSON.stringify({ id, base64, filename, mimeType }))` resolved by `window.__flutterBridgeResolve(id, status)`.
   - Status mapping in JS:
     - `'ok'` → `Poster Photos mein save ho gaya (Squad Poster album): <filename>`
     - `'shared'` → `Share sheet khul gaya — wahan se Save Image ya share kar sakte ho.`
     - `'permission'` → `Photos permission Allow karo, phir dubara try karo.`
     - `'error'` → `Poster save nahi ho paya. Dobara try karo.`
   - Retain existing `window.AndroidSaver` branch as fallback if ever run outside Flutter.
3. **Native Storage Bridge (`FlutterStorage`):**
   - Replace direct-only IndexedDB reliance in `load()` / `persist()` with an async bridge (`window.FlutterStorage.postMessage(JSON.stringify({ id, action: 'load' | 'save', payload }))`) backed by `squadposter_state.json` in `getApplicationDocumentsDirectory()`.
   - Best-effort mirror to IndexedDB so it degrades gracefully in any browser context.

### 4.4 Flutter & Native Layer (`lib/` + `ios/` + `android/`)
- **`PosterHomePage` (`lib/poster_page.dart`):**
  - Renders `SafeArea` + `WebViewWidget` over a theme-matched `Scaffold` (`#eef2f9` light / `#060b18` dark).
  - Loads `assets/web/index.html` via `loadFlutterAsset('assets/web/index.html')`.
  - Handles `FlutterSaver` and `FlutterStorage` `JavaScriptChannel` messages safely (parsing JSON payloads and calling back into JS via `runJavaScript`).
  - Configures `AndroidWebViewController` `setOnShowFileSelector` (using `file_picker` or Android photo chooser only if needed on Android) — or wait: note `webview_flutter_android` file selection requires `setOnShowFileSelector`! *Call made:* handle iOS `<input type="file">` natively via `WKWebView`, and include clean Android file picker support in `bootstrap.sh`/manifest if testing on Android.
- **`PosterSaver` (`lib/services/poster_saver.dart`):**
  - Decodes base64 to `Uint8List`.
  - Checks `Gal.hasPermission(toAlbum: true)`; if false, calls `Gal.requestPermission(toAlbum: true)`.
  - If granted, calls `Gal.putImageBytes(bytes, album: 'Squad Poster', name: filename)` and returns `'ok'`.
  - If permission is denied, writes a temp file and opens the iOS Share sheet via `Share.shareXFiles([XFile(tempPath, mimeType: mimeType)])`, returning `'shared'` (or `'permission'` if cancelled/unavailable).
- **`StateStorage` (`lib/services/state_storage.dart`):**
  - Reads/writes `squadposter_state.json` atomically (`squadposter_state.json.tmp` → rename) under `getApplicationDocumentsDirectory()`.
- **iOS Identity & `Info.plist`:**
  - `CFBundleDisplayName`: `Squad Poster`
  - Bundle ID default: `com.elitestrikers.squadposter` (Sideloadly automatically re-signs with the user's free Apple ID when sideloading from Windows).
  - Privacy keys: `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, `NSCameraUsageDescription`.
  - AppIcon: 1024x1024 opaque PNG extracted/upscaled from `SquadPoster (2).apk`'s `ic_launcher.png` with `#030817` background fill and `remove_alpha_ios: true`.
- **Android Target *(Call Made)*:**
  - Secondary fresh target with `applicationId`: `com.elitestrikers.squadposter.flutter` so it can be installed alongside `SquadPoster (2).apk` without signature conflict; no IndexedDB migration from the old APK.

### 4.5 Cloud Build Pipeline (`.github/workflows/build-ios-ipa.yml` & `codemagic.yaml`)
- GitHub Actions (`macos-latest`, `subosito/flutter-action@v2`, `channel: 'stable'`):
  1. Run `bash scripts/bootstrap.sh` (creates `ios/` & `android/`, applies `Info.plist`, generates icons).
  2. Run `flutter analyze` and `flutter test`.
  3. Run `flutter build ios --release --no-codesign`.
  4. Package `build/ios/iphoneos/Runner.app` into `Payload/Runner.app` → `SquadPoster-unsigned.ipa`.
  5. Upload `SquadPoster-unsigned.ipa` as artifact `SquadPoster-unsigned-ipa` so the user downloads it directly on Windows and installs onto iPhone via **Sideloadly**.

---

## 5. What Is Left to the Builder

- Exact Dart class and test implementations (`PosterSaver`, `StateStorage`, `PosterPage`, JS bridge parser, and unit/widget tests).
- Exact `scripts/bootstrap.sh` shell logic (including updating iOS Deployment Target to 13.0 in `Podfile`/`project.pbxproj` if `flutter create` defaults lower, and setting Android `applicationId`).
- Writing the icon upscaler/alpha-remover script to build `assets/icon/app_icon.png` cleanly from `SquadPoster (2).apk`'s `ic_launcher.png` (`192x192` → `1024x1024` opaque PNG).
- Verifying `assets/web/index.html` modifications carefully so no existing template rendering or Hinglish messaging regresses.
