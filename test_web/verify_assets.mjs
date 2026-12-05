import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

const htmlPath = path.join(root, 'assets', 'web', 'index.html');
assert.ok(fs.existsSync(htmlPath), `Missing ${htmlPath}`);
const html = fs.readFileSync(htmlPath, 'utf8');
assert.ok(html.length > 400000, `Unexpected small index.html size: ${html.length}`);
assert.ok(html.includes('<title>Squad Poster Maker</title>'), 'Missing Squad Poster Maker title');
assert.ok(html.includes('@font-face'), 'Missing embedded @font-face declarations');

const iconPath = path.join(root, 'assets', 'icon', 'app_icon.png');
assert.ok(fs.existsSync(iconPath), `Missing ${iconPath}`);
const png = fs.readFileSync(iconPath);
const sig = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
assert.ok(png.subarray(0, 8).equals(sig), 'app_icon.png is not a valid PNG signature');
assert.equal(png.subarray(12, 16).toString('ascii'), 'IHDR', 'Missing IHDR chunk');
const width = png.readUInt32BE(16);
const height = png.readUInt32BE(20);
const bitDepth = png.readUInt8(24);
const colorType = png.readUInt8(25);
assert.equal(width, 1024, `Expected width 1024, got ${width}`);
assert.equal(height, 1024, `Expected height 1024, got ${height}`);
assert.equal(bitDepth, 8, `Expected bitDepth 8, got ${bitDepth}`);
assert.equal(colorType, 2, `Expected opaque RGB colorType 2 (no alpha), got ${colorType}`);

console.log('verify_assets PASS:', { htmlBytes: html.length, width, height, colorType });
