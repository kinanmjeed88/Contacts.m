const test = require('node:test');
const assert = require('node:assert/strict');
const { IMAGE_FILES, createPage, isValidProject, templateName, escapeText } = require('../document-model.js');

test('creates a logical A4 page and names actual scanned samples', () => {
  assert.deepEqual(createPage(), { width: 595, height: 842, background: null, items: [] });
  assert.equal(templateName(IMAGE_FILES[0], 0), 'مديرية التربية · كتاب رسمي');
  assert.equal(IMAGE_FILES.length, 23);
});

test('validates bounded multi-page projects and rejects unsafe/corrupt payloads', () => {
  const valid = { version: 1, pages: [{ width: 595, height: 842, background: IMAGE_FILES[0], items: [{ id: 't1', type: 'text', x: 2, y: 3, w: 200, h: 40, text: 'كتاب رسمي' }] }] };
  assert.equal(isValidProject(valid), true);
  assert.equal(isValidProject({ ...valid, pages: [] }), false);
  assert.equal(isValidProject({ ...valid, pages: [{ ...valid.pages[0], background: '../secret.jpg' }] }), false);
  assert.equal(isValidProject({ ...valid, pages: [{ ...valid.pages[0], width: 20000 }] }), false);
  assert.equal(isValidProject({ ...valid, pages: [{ ...valid.pages[0], items: [{ ...valid.pages[0].items[0], x: 580 }] }] }), false);
  assert.equal(isValidProject({ ...valid, pages: [{ ...valid.pages[0], items: [{ ...valid.pages[0].items[0], type: 'image', src: 'javascript:alert(1)' }] }] }), false);
});

test('escapes text for safe use in UI markup', () => {
  assert.equal(escapeText('<كتاب & "رسمي">'), '&lt;كتاب &amp; &quot;رسمي&quot;&gt;');
});
