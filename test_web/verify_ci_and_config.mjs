import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

// 1. iOS Info.plist overrides JSON
const iosOverridesPath = path.join(root, 'overrides', 'ios', 'info_plist_overrides.json');
assert.ok(fs.existsSync(iosOverridesPath), `Missing ${iosOverridesPath}`);
const iosOverrides = JSON.parse(fs.readFileSync(iosOverridesPath, 'utf8'));
assert.equal(iosOverrides.CFBundleDisplayName, 'Squad Poster');
for (const key of [
  'NSPhotoLibraryUsageDescription',
  'NSPhotoLibraryAddUsageDescription',
  'NSCameraUsageDescription',
]) {
  assert.ok(
    typeof iosOverrides[key] === 'string' && iosOverrides[key].length > 10,
    `Missing or short iOS privacy key: ${key}`,
  );
}

// 2. AndroidManifest.xml override
const androidManifestPath = path.join(root, 'overrides', 'android', 'AndroidManifest.xml');
assert.ok(fs.existsSync(androidManifestPath), `Missing ${androidManifestPath}`);
const manifest = fs.readFileSync(androidManifestPath, 'utf8');
assert.ok(manifest.includes('android:label="Squad Poster"'), 'AndroidManifest must set label Squad Poster');
assert.ok(manifest.includes('android:icon="@mipmap/launcher_icon"'), 'AndroidManifest must reference launcher_icon');
assert.ok(manifest.includes('READ_MEDIA_IMAGES'), 'Missing READ_MEDIA_IMAGES permission');
assert.ok(manifest.includes('WRITE_EXTERNAL_STORAGE'), 'Missing WRITE_EXTERNAL_STORAGE permission');

// 3. .gitattributes ensures LF for shell scripts
const gitattributesPath = path.join(root, '.gitattributes');
assert.ok(fs.existsSync(gitattributesPath), 'Missing .gitattributes');
assert.match(fs.readFileSync(gitattributesPath, 'utf8'), /\*\.sh\s+text\s+eol=lf/);

// 4. scripts/bootstrap.sh
const bootstrapPath = path.join(root, 'scripts', 'bootstrap.sh');
assert.ok(fs.existsSync(bootstrapPath), `Missing ${bootstrapPath}`);
const bootstrap = fs.readFileSync(bootstrapPath, 'utf8');
assert.ok(!bootstrap.includes('\r\n'), 'scripts/bootstrap.sh must use LF line endings');
assert.ok(bootstrap.includes('flutter create'), 'bootstrap.sh must scaffold with flutter create');
assert.ok(bootstrap.includes('mktemp -d'), 'bootstrap.sh must scaffold in temp dir to avoid overwriting lib/assets');
assert.ok(bootstrap.includes('13.0'), 'bootstrap.sh must set iOS 13.0 deployment target');
assert.ok(bootstrap.includes('com.elitestrikers.squadposter'), 'bootstrap.sh must set iOS bundle id');
assert.ok(
  bootstrap.includes('com.elitestrikers.squadposter.flutter'),
  'bootstrap.sh must set distinct Android applicationId',
);
assert.ok(bootstrap.includes('flutter_launcher_icons'), 'bootstrap.sh must run flutter_launcher_icons');
assert.ok(
  bootstrap.indexOf('flutter pub get') < bootstrap.indexOf('platform :ios'),
  'bootstrap.sh must run flutter pub get before patching Podfile',
);
assert.ok(bootstrap.includes('minSdk'), 'bootstrap.sh must ensure Android minSdk 24');

// 5. GitHub Actions workflow
const workflowPath = path.join(root, '.github', 'workflows', 'build-ios-ipa.yml');
assert.ok(fs.existsSync(workflowPath), `Missing ${workflowPath}`);
const workflow = fs.readFileSync(workflowPath, 'utf8');
assert.ok(workflow.includes('macos-latest'), 'Workflow must run on macos-latest');
assert.ok(workflow.includes('subosito/flutter-action@v2'), 'Workflow must setup Flutter');
assert.ok(workflow.includes('scripts/bootstrap.sh'), 'Workflow must run scripts/bootstrap.sh');
assert.ok(workflow.includes('flutter analyze'), 'Workflow must run flutter analyze');
assert.ok(workflow.includes('flutter test'), 'Workflow must run flutter test');
assert.ok(workflow.includes('node test_web/bridge_test.mjs'), 'Workflow must run web bridge tests');
assert.ok(workflow.includes('flutter build ios --release --no-codesign'), 'Workflow must build unsigned iOS app');
assert.ok(workflow.includes('cp -a'), 'Workflow must preserve symlinks with cp -a');
assert.ok(workflow.includes('zip -ry'), 'Workflow must preserve symlinks with zip -ry');
assert.ok(workflow.includes('SquadPoster-unsigned.ipa'), 'Workflow must package SquadPoster-unsigned.ipa');

// 6. Codemagic & README
const codemagicPath = path.join(root, 'codemagic.yaml');
assert.ok(fs.existsSync(codemagicPath), `Missing ${codemagicPath}`);
const codemagic = fs.readFileSync(codemagicPath, 'utf8');
assert.ok(codemagic.includes('SquadPoster-unsigned.ipa'));
assert.ok(codemagic.includes('cp -a') && codemagic.includes('zip -ry'));

const readmePath = path.join(root, 'README.md');
assert.ok(fs.existsSync(readmePath), `Missing ${readmePath}`);
const readme = fs.readFileSync(readmePath, 'utf8');
assert.ok(readme.includes('Sideloadly'), 'README must explain Sideloadly install');
assert.ok(readme.includes('SquadPoster-unsigned.ipa'), 'README must name SquadPoster-unsigned.ipa');

console.log('verify_ci_and_config PASS');
