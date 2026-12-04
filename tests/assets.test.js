const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');

const root = path.join(__dirname, '..');
const images = fs.readdirSync(root).filter(name => /\.(png|jpe?g|webp|svg|pdf)$/i.test(name));
function jpegSize(name) {
  const data = fs.readFileSync(path.join(root, name));
  assert.equal(data[0], 0xff); assert.equal(data[1], 0xd8);
  for (let i = 2; i < data.length - 9;) {
    if (data[i] !== 0xff) { i++; continue; }
    const marker = data[i + 1]; i += 2;
    if (marker === 0xd8 || marker === 0xd9 || marker === 0x01 || (marker >= 0xd0 && marker <= 0xd7)) continue;
    const length = data.readUInt16BE(i);
    if ([0xc0,0xc1,0xc2,0xc3,0xc5,0xc6,0xc7,0xc9,0xca,0xcb,0xcd,0xce,0xcf].includes(marker))
      return { width: data.readUInt16BE(i + 5), height: data.readUInt16BE(i + 3) };
    i += length;
  }
  throw new Error(`JPEG dimensions missing: ${name}`);
}

test('all tracked source samples are indexed and have readable dimensions', () => {
  const catalog = fs.readFileSync(path.join(root, 'document-model.js'), 'utf8');
  assert.equal(images.length, 23);
  for (const name of images) {
    assert.ok(catalog.includes(name), `${name} absent from template catalog`);
    const { width, height } = jpegSize(name);
    assert.ok(width > 0 && height > 0);
  }
});

test('exact duplicate image groups remain detectable without deleting originals', () => {
  const hashes = new Map();
  for (const name of images) {
    const hash = crypto.createHash('sha256').update(fs.readFileSync(path.join(root, name))).digest('hex');
    hashes.set(hash, [...(hashes.get(hash) || []), name]);
  }
  const duplicates = [...hashes.values()].filter(group => group.length > 1).map(g => g.length).sort();
  assert.deepEqual(duplicates, [2, 2, 2]);
});
