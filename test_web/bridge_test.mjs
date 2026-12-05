import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const html = fs.readFileSync(path.join(root, 'assets', 'web', 'index.html'), 'utf8');

// 1. Static HTML / UI Parity assertions
assert.match(
  html,
  /<meta\s+name="viewport"\s+content="[^"]*viewport-fit=cover[^"]*"/i,
  'viewport meta tag must include viewport-fit=cover',
);
const EXPECTED_TEMPLATES = [
  'stadium','gold','sheet','neon','hero',
  'broadcast','fire','retro','comic','turf','cyber','sunset','frost','tricolor','luxury','split','trophy',
];
for (const tplId of EXPECTED_TEMPLATES) {
  assert.ok(html.includes(`'${tplId}'`), `Missing template ${tplId}`);
}
assert.equal(
  (html.match(/@font-face/g) || []).length,
  5,
  'Expected all 5 embedded @font-face rules',
);
assert.match(html, /<html lang="en">/i, 'html lang should be en');
assert.ok(html.includes('id="openTemplates"'), 'Missing openTemplates button');
assert.ok(html.includes('>Templates</button>'), 'openTemplates should read Templates without counts');
assert.ok(html.includes('id="tplScreen"'), 'Missing dedicated tplScreen view');
assert.ok(html.includes('<h2>Templates</h2>'), 'tplScreen heading should read Templates without counts');
assert.ok(html.includes('id="closeTemplates"'), 'Missing closeTemplates button');
assert.ok(html.includes('Download Poster (PNG)'), 'Missing primary PNG export button');
assert.ok(html.includes('JPG (Smaller)'), 'Missing JPG export button');
assert.ok(html.includes('id="openLogos"'), 'Missing openLogos button');
assert.ok(html.includes('>Logo</button>'), 'openLogos should read Logo without 3D or counts');
assert.ok(html.includes('id="logoScreen"'), 'Missing logoScreen gallery dialog');
assert.ok(html.includes('<h2>Logo</h2>'), 'logoScreen heading should read Logo without 3D or counts');
assert.ok(html.includes('id="closeLogos"'), 'Missing closeLogos button');
assert.ok(html.includes('id="logos"'), 'Missing #logos grid');
for (const banned of ['Template chuno', 'Poster download karo', 'Sab player photos hatao', 'Pakka? Dobara dabao', 'Aur bench:', '3D Logos', '3D Team Logos', 'Templates (17)', 'Logos (60)']) {
  assert.ok(!html.includes(banned), `Found disallowed string: ${banned}`);
}

// Extract inline <script> block from HTML
const scriptStart = html.indexOf('<script>');
const scriptEnd = html.lastIndexOf('</script>');
assert.ok(scriptStart !== -1 && scriptEnd > scriptStart, 'Could not locate inline script');
const scriptSource = html.slice(scriptStart + '<script>'.length, scriptEnd);

function createMockRuntime({ flutterStorage, flutterSaver, idbStore = new Map() } = {}) {
  const elements = new Map();
  const statusEl = { textContent: '' };
  elements.set('status', statusEl);

  const makeCtx = () => ({
    save() {},
    restore() {},
    scale() {},
    translate() {},
    rotate() {},
    transform() {},
    setTransform() {},
    beginPath() {},
    closePath() {},
    moveTo() {},
    lineTo() {},
    arc() {},
    arcTo() {},
    ellipse() {},
    bezierCurveTo() {},
    quadraticCurveTo() {},
    fill() {},
    stroke() {},
    clip() {},
    fillRect() {},
    strokeRect() {},
    rect() {},
    fillText() {},
    strokeText() {},
    drawImage() {},
    setLineDash() {},
    measureText: () => ({ width: 100 }),
    getImageData: (_x, _y, w, h) => ({ data: new Uint8ClampedArray(w * h * 4) }),
    putImageData() {},
    createLinearGradient: () => ({ addColorStop() {} }),
    createRadialGradient: () => ({ addColorStop() {} }),
  });

  const makeEl = (tag) => {
    const node = {
      tagName: String(tag).toUpperCase(),
      style: {},
      dataset: {},
      className: '',
      value: '',
      children: [],
      textContent: '',
      width: 1170,
      height: 1280,
      attributes: {},
      setAttribute(k, v) {
        this.attributes[k] = String(v);
      },
      removeAttribute(k) {
        delete this.attributes[k];
      },
      addEventListener(ev, fn) {
        (this.listeners ||= {})[ev] = fn;
      },
      append(...kids) {
        this.children.push(...kids);
      },
      replaceChildren(...kids) {
        this.children = [...kids];
      },
      remove() {},
      click() {},
      querySelector: () => makeEl('canvas'),
      getContext: () => makeCtx(),
      toBlob: (cb, type) => {
        cb({ type: type || 'image/png', data: 'fake-blob-bytes' });
      },
    };
    return node;
  };

  for (const id of [
    'poster',
    'templates',
    'tplCats',
    'tplScreen',
    'openTemplates',
    'closeTemplates',
    'currentTplName',
    'headerSquadNote',
    'logos',
    'logoScreen',
    'openLogos',
    'closeLogos',
    'logoCats',
    'currentLogoName',
    'openLogosForm',
    'players',
    'bench',
    'cap',
    'vc',
    'wk',
    'vs',
    'cut',
    'tol',
    'fz',
    'fx',
    'fy',
    'fullState',
    'fullFile',
    'fullReset',
    'logoFile',
    'logoReset',
    'clearPhotos',
    'reset',
    'png',
    'jpg',
    'saveApp',
    'day',
    'date',
    'depart',
    'start',
    'ground',
    'city',
    'ball',
    'team',
    'tagline',
    'title',
    'l1',
    'l2',
    'r1',
    'r2',
    'color',
  ]) {
    elements.set(id, makeEl(id === 'poster' ? 'canvas' : 'div'));
  }

  class MockImage {
    set src(_v) {}
  }

  class MockFileReader {
    readAsDataURL(blob) {
      queueMicrotask(() => {
        this.result = `data:${blob.type};base64,ZmFrZUJhc2U2NA==`;
        if (this.onload) this.onload();
      });
    }
  }

  const fakeIndexedDB = {
    open() {
      const req = {
        result: {
          createObjectStore() {},
          transaction: () => ({
            objectStore: () => ({
              get: (k) => {
                const q = {};
                queueMicrotask(() => {
                  q.result = idbStore.get(k) ?? null;
                  if (q.onsuccess) q.onsuccess();
                });
                return q;
              },
              put: (v, k) => {
                idbStore.set(k, v);
              },
            }),
          }),
        },
      };
      queueMicrotask(() => {
        if (req.onsuccess) req.onsuccess();
      });
      return req;
    },
  };

  const sandbox = {
    console,
    Math,
    Date,
    Promise,
    JSON,
    Object,
    Array,
    String,
    Number,
    Boolean,
    RegExp,
    Error,
    Uint8Array,
    Int32Array,
    Map,
    Set,
    setTimeout: (fn, ms) => globalThis.setTimeout(fn, Math.min(ms || 0, 20)),
    clearTimeout: globalThis.clearTimeout,
    requestAnimationFrame: () => 1,
    cancelAnimationFrame: () => {},
    Image: MockImage,
    FileReader: MockFileReader,
    Option: function Option(text, value) {
      this.text = text;
      this.value = value;
    },
    URL: {
      createObjectURL: () => 'blob:mock',
      revokeObjectURL: () => {},
    },
    indexedDB: fakeIndexedDB,
    document: {
      getElementById: (id) => elements.get(id) || makeEl('div'),
      createElement: (tag) => makeEl(tag),
      createTextNode: (t) => ({ textContent: t }),
      body: { append() {} },
      fonts: { load: () => Promise.resolve([]) },
    },
    window: null,
  };
  sandbox.window = sandbox;
  if (flutterStorage) sandbox.FlutterStorage = flutterStorage;
  if (flutterSaver) sandbox.FlutterSaver = flutterSaver;

  vm.createContext(sandbox);
  vm.runInContext(scriptSource, sandbox);
  sandbox.evalSetTeam = (name) => vm.runInContext(`S.team = ${JSON.stringify(name)};`, sandbox);
  sandbox.evalDrawTemplate = (tpl) => vm.runInContext(`S.template = ${JSON.stringify(tpl)}; draw(ctx);`, sandbox);
  return { sandbox, statusEl, elements };
}

// 1b. Render all 17 templates without throwing & verify dynamic header team name
{
  const { sandbox, elements } = createMockRuntime({});
  await new Promise((r) => setTimeout(r, 40));
  const tplCount = vm.runInContext('TEMPLATES.length', sandbox);
  assert.ok(tplCount >= 120, `Expected >= 120 templates, got ${tplCount}`);
  const uniqueTplIds = vm.runInContext('new Set(TEMPLATES.map(t => t[0])).size', sandbox);
  assert.equal(uniqueTplIds, tplCount, 'Template IDs must all be unique');
  vm.runInContext(`for (const t of TEMPLATES) { S.template = t[0]; draw(ctx); } S.template = 'stadium';`, sandbox);

  const logoCount = vm.runInContext('LOGOS.length', sandbox);
  assert.ok(logoCount >= 165, `Expected >= 165 built-in logos, got ${logoCount}`);
  const uniqueLogoIds = vm.runInContext('new Set(LOGOS.map(l => l[0])).size', sandbox);
  assert.equal(uniqueLogoIds, logoCount, 'Logo IDs must all be unique');
  vm.runInContext(`for (const l of LOGOS) { S.logoPreset = l[0]; draw(ctx); } S.logoPreset = null;`, sandbox);

  sandbox.openTplScreen();
  assert.equal(elements.get('tplScreen').hidden, false);
  assert.equal(elements.get('templates').children.length, tplCount);
  assert.ok(!/\(\d+\)/.test(elements.get('tplCats').children[0].textContent));

  sandbox.openLogoScreen();
  assert.equal(elements.get('logoScreen').hidden, false);
  assert.equal(elements.get('logos').children.length, logoCount + 1);
  assert.ok(!/\(\d+\)/.test(elements.get('logoCats').children[0].textContent));
  elements.get('logoCats').children[2].onclick();
  assert.ok(elements.get('logos').children.length > 10 && elements.get('logos').children.length < logoCount);
  elements.get('logos').children[1].onclick();
  assert.equal(elements.get('logoScreen').hidden, true);
  elements.get('logoReset').onclick();
  assert.equal(elements.get('currentLogoName').textContent, 'Auto / Default');
  assert.equal(elements.get('headerSquadNote').textContent, 'Preloaded with your Elite Strikers squad details.');
  elements.get('team').listeners.input({ target: { value: 'Mumbai Champs' } });
  assert.equal(elements.get('headerSquadNote').textContent, 'Preloaded with your Mumbai Champs squad details.');
  elements.get('team').listeners.input({ target: { value: '' } });
  assert.equal(elements.get('headerSquadNote').textContent, 'Preloaded with your squad details.');
  for (const tplId of EXPECTED_TEMPLATES) {
    sandbox.evalDrawTemplate(tplId);
  }
  await new Promise((r) => setTimeout(r, 40));
}

// 2. Test FlutterStorage load/save and null/corrupt handling
{
  const storageCalls = [];
  const { sandbox } = createMockRuntime({
    flutterStorage: {
      postMessage(raw) {
        const msg = JSON.parse(raw);
        storageCalls.push(msg);
        if (msg.action === 'load') {
          sandbox.__flutterBridgeResolve(
            msg.id,
            JSON.stringify({ team: 'Saved XI', players: [{ name: 'A', photo: null, zoom: 1, x: 50, y: 15 }] }),
          );
        } else if (msg.action === 'save') {
          sandbox.__flutterBridgeResolve(msg.id, 'ok');
        }
      },
    },
  });

  const loaded = await sandbox.load();
  assert.equal(loaded.team, 'Saved XI');
  assert.equal(storageCalls[0].action, 'load');

  sandbox.evalSetTeam('Mumbai Champs');
  sandbox.persist();
  await new Promise((r) => setTimeout(r, 60));
  const saveCall = storageCalls.find((c) => c.action === 'save');
  assert.ok(saveCall, 'persist() must invoke FlutterStorage save');
  assert.equal(JSON.parse(saveCall.payload).team, 'Mumbai Champs');
}

// 3. Test corrupt JSON from FlutterStorage falls back safely without throwing
{
  const { sandbox } = createMockRuntime({
    flutterStorage: {
      postMessage(raw) {
        const msg = JSON.parse(raw);
        sandbox.__flutterBridgeResolve(msg.id, msg.action === 'load' ? '{broken-json' : 'ok');
      },
    },
  });
  const loaded = await sandbox.load();
  assert.equal(loaded, null);
}

// 4. Test FlutterSaver status responses for ok / shared / permission / error
for (const [statusCode, expectedText] of [
  ['ok', 'Squad Poster'],
  ['shared', 'Share sheet opened'],
  ['permission', 'Photos permission'],
  ['error', 'Could not save poster'],
]) {
  const saverCalls = [];
  const { sandbox, statusEl } = createMockRuntime({
    flutterSaver: {
      postMessage(raw) {
        const msg = JSON.parse(raw);
        saverCalls.push(msg);
        queueMicrotask(() => sandbox.__flutterBridgeResolve(msg.id, statusCode));
      },
    },
  });

  await sandbox.download('png');
  assert.equal(saverCalls.length, 1);
  assert.equal(saverCalls[0].base64, 'ZmFrZUJhc2U2NA==');
  assert.equal(saverCalls[0].mimeType, 'image/png');
  assert.ok(saverCalls[0].filename.endsWith('_Squad.png'));
  assert.ok(
    statusEl.textContent.includes(expectedText),
    `Expected status "${statusEl.textContent}" to include "${expectedText}"`,
  );
}

// 5. Test browser IndexedDB fallback when FlutterStorage is absent, plus empty-players safety
{
  const idbStore = new Map([['state', { team: 'IDB XI', players: [] }]]);
  const { sandbox } = createMockRuntime({ idbStore });
  const loaded = await sandbox.load();
  assert.equal(loaded.team, 'IDB XI');
  await new Promise((r) => setTimeout(r, 40));
}

console.log('bridge_test PASS');
